extends Node
## g640 probe (`--g640-probe`, test only, headless is fine; quits when done). Once the level has settled:
##   [keep]   every puff system with a soft edge over 1 m (haze577) and every smoke column: how much of it is left where it stands,
##            as Vesk's camera sees it from 9 m on eight sides (share of its light that gets past the soft edge), with the old
##            edge (half a particle, 2 m at most; smoke 1.2 m) and with today's. Gaps are measured with rays on the colliders.
##   [lens]   smoke, flame and puff looks with nothing that fades them as the camera comes close
##   [box]    GPU systems and bird flocks whose visibility box is smaller than where they really draw
const H := preload("res://scripts/level/haze577/haze577.gd")
const SMOKE := preload("res://shaders/smoke_particle.gdshader")

func _ready() -> void:
	get_viewport().disable_3d = true          # nothing to draw: quick under xvfb too (there the flocks report their real boxes)
	await get_tree().create_timer(22.0, false).timeout
	var L: Node3D = Game.level
	await get_tree().physics_frame
	var sp := L.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new(); rng.seed = 640
	var lens := {}
	for k in ["CPUParticles3D", "GPUParticles3D"]:
		for g in L.find_children("*", k, true, false):
			var quad := H._quad(g)
			var m: Material = g.material_override if g.material_override else (quad.material if quad else null)
			if m == null: continue
			if m is ShaderMaterial:
				var sm := m as ShaderMaterial
				var key := sm.shader.resource_path.get_file() if sm.shader.resource_path != "" else sm.shader.code.left(50).c_escape()
				if not sm.shader.code.contains("near_fade"): lens[key] = int(lens.get(key, 0)) + 1
			elif m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
				lens["std " + m.albedo_color.to_html()] = int(lens.get("std " + m.albedo_color.to_html(), 0)) + 1
			if quad == null: continue
			var wide := H.width(g, quad)
			var now := 0.0; var old := clampf(wide * 0.5, 0.2, 2.0)
			if m is ShaderMaterial and (m as ShaderMaterial).shader == SMOKE: now = maxf(1.2, float((m as ShaderMaterial).get_shader_parameter("soft_k")) * wide); old = 1.2
			elif m is StandardMaterial3D and m.proximity_fade_enabled: now = m.proximity_fade_distance
			if now <= 1.0: continue
			var a := 0.0; var b := 0.0; var worst := 1.0; var c := 0
			for side in 8:
				var ang := TAU * side / 8.0
				var eye: Vector3 = g.global_position + Vector3(cos(ang) * 9.0, 1.6, sin(ang) * 9.0)
				var sa := 0.0; var sb := 0.0; var sc := 0
				for i in 40:
					var p := _at(g, rng)
					var r := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5
					if r.length() > 0.5: continue
					var fwd := (p - eye).normalized(); var right := fwd.cross(Vector3.UP).normalized(); var up := right.cross(fwd)
					var q := p + (right * r.x + up * r.y) * wide * 0.6
					var d := (q - eye).normalized()
					if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(eye, q)).is_empty(): sc += 1; continue
					var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + d * 30.0))
					var gap: float = 30.0 if hit.is_empty() else (hit.position as Vector3).distance_to(q) * d.dot(fwd)
					sa += smoothstep(0.0, old, gap); sb += smoothstep(0.0, now, gap); sc += 1
				a += sa; b += sb; c += sc
				if sa > 4.0: worst = minf(worst, sb / sa)
			print("[keep] %.2f worst side %.2f | wide %.1f edge %.2f -> %.2f | seen %.2f | %s %s" % [b / maxf(a, 0.01), worst, wide, old, now, a / maxi(c, 1), g.global_position.snapped(Vector3.ONE * 0.1), L.get_path_to(g)])
	for k in lens: print("[lens] x%d %s" % [lens[k], k])
	for n in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = n.multimesh
		if mm == null or not (n.material_override is ShaderMaterial) or not (n.material_override as ShaderMaterial).shader.code.contains("shoulder angle"): continue
		print("[box] flock %s x%d box %s margin %.1f" % [L.get_path_to(n), mm.instance_count, n.get_aabb(), n.extra_cull_margin])
	for g in L.find_children("*", "GPUParticles3D", true, false):
		if g.draw_pass_1 and g.draw_pass_1.surface_get_material(0) is ShaderMaterial: print("[box] %s %s box %s scale %s" % [L.get_path_to(g), g.draw_pass_1.surface_get_material(0).shader.resource_path.get_file(), g.visibility_aabb, g.global_basis.get_scale()])
	print("[g640] done"); get_tree().quit()

## where one of its puffs could be: a random moment of its life
func _at(g: GeometryInstance3D, rng: RandomNumberGenerator) -> Vector3:
	var u := rng.randf(); var dir := Vector3.UP; var v := 0.0; var grav := Vector3.ZERO; var e := Vector3.ZERO; var life := 1.0
	var j := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
	if g is CPUParticles3D:
		var c := g as CPUParticles3D; life = c.lifetime; dir = c.direction; v = lerpf(c.initial_velocity_min, c.initial_velocity_max, rng.randf()); grav = c.gravity
		e = j * c.emission_box_extents if c.emission_shape == CPUParticles3D.EMISSION_SHAPE_BOX else (j * c.emission_sphere_radius if c.emission_shape == CPUParticles3D.EMISSION_SHAPE_SPHERE else Vector3.ZERO)
	else:
		var gp := g as GPUParticles3D; life = gp.lifetime; var pm := gp.process_material as ParticleProcessMaterial
		if pm:
			dir = pm.direction; v = lerpf(pm.initial_velocity_min, pm.initial_velocity_max, rng.randf()); grav = pm.gravity
			e = j * pm.emission_box_extents if pm.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_BOX else j * pm.emission_sphere_radius
	var t := u * life
	return g.global_transform * (e + dir.normalized() * v * t) + grav * 0.5 * t * t
