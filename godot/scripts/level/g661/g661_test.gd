extends Node
## g661 check in the real level, no window needed: godot --headless --path . --quit-after 6000 -- --no-title --no-bots --no-cutscenes --quality=pc
##   --g661-force --img496-force --g661-test --save=g661_t      ("[g661-test] ALL PASS" or FAIL lines)
var g: Node
var bad := 0

func _ok(what: String, yes: bool, more := "") -> void:
	print("[g661-test] %s: %s %s" % ["pass" if yes else "FAIL", what, more]); bad += int(not yes)

func _ready() -> void:
	g = get_parent()
	while not g._found: await get_tree().process_frame
	for k: String in ["birds", "drone", "fan"]: _ok(k + " redrawn", int(g.stats.get(k, 0)) > 0, str(g.stats.get(k, 0)))
	_ok("nothing without a reason", not g.left.has("shader"), str(g.left))
	var L := g.get_parent()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g661-dump="): load("res://scripts/level/g661/g661_cost.gd").dump(L, a.get_slice("=", 1))
	_ok("idle turbines left as they are", L.turbines.size() == 3 and not g.stats.has("turbine"))
	for tb: Dictionary in L.turbines: tb.spin = 9.0
	Game.player.rope.visible = true
	await get_tree().process_frame; await get_tree().process_frame
	_ok("working turbines redrawn", int(g.stats.get("turbine", 0)) >= 3, str(g.stats.get("turbine", 0)))
	_ok("rope left alone" if not g.rope_on else "rope redrawn", (int(g.stats.get("rope", 0)) >= 1) == g.rope_on)
	for tb: Dictionary in L.turbines: tb.spin = 0.08
	Game.player.rope.visible = false
	await get_tree().process_frame; await get_tree().process_frame
	_ok("turbines put back", g._wheels.all(func(w: Array) -> bool: return not w[2]))
	# the far plane: two values in turn, never the camera's own, and its own again as soon as TAA is off
	var cam := get_viewport().get_camera_3d()
	get_viewport().use_taa = false; await get_tree().process_frame; await get_tree().process_frame
	var own := cam.far; var seen := {}
	get_viewport().use_taa = true
	await get_tree().process_frame; await get_tree().process_frame
	for i in 6: seen[snappedf(cam.far / own, 0.001)] = true; await get_tree().process_frame
	_ok("camera is not blended between ticks", not cam.is_physics_interpolated())
	_ok("two far values", seen.size() == 2 and not seen.has(1.0), str(seen.keys()))
	var other := Camera3D.new(); other.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; g.get_parent().add_child(other); other.current = true
	await get_tree().process_frame; await get_tree().process_frame
	_ok("far put back when another camera takes over", is_equal_approx(cam.far, own))
	cam.current = true; other.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	get_viewport().use_taa = false; await get_tree().process_frame; await get_tree().process_frame
	_ok("far put back when TAA is off", is_equal_approx(cam.far, own), str(cam.far))
	_ok("sea cut taken off with it", L.get_node("Below84/Sea").material_override.get_shader_parameter("far_end") > 90000.0)
	get_viewport().use_taa = true
	# the two far values draw nothing the camera's own didn't: only the sea reaches past it, and that is cut there
	await get_tree().process_frame; await get_tree().process_frame
	var past := PackedStringArray(); var from := cam.global_position
	for v: VisualInstance3D in L.get_parent().find_children("*", "VisualInstance3D", true, false):
		if not v.is_visible_in_tree() or v is Light3D: continue
		var b := v.global_transform * v.get_aabb(); var d := 0.0
		for i in 8: d = maxf(d, from.distance_to(b.get_endpoint(i)))
		if d <= own: continue
		if v is MeshInstance3D:      # (the corner of its box is farther than anything drawn)
			d = 0.0
			for c: Vector3 in v.mesh.get_faces(): d = maxf(d, from.distance_to(v.global_transform * c))
		if d <= own: continue
		if v is MeshInstance3D and v.material_override is ShaderMaterial and v.material_override.shader.code.contains("smoothstep(1300.0, 1900.0, d)"): continue      # (cloud sheets, see-through by 1900 m)
		if v.name == "Sea" and is_equal_approx(v.material_override.get_shader_parameter("far_end"), own): continue
		past.append("%s %d m" % [v.get_path(), d])
	_ok("draws no farther than before", past.is_empty() and L.has_node("Below84/Sea"), "%s" % past)
	print("[g661-test] shaders made: %d in %.1f ms" % [g.made, g.made_ms])
	print("[g661-test] ", "ALL PASS" if bad == 0 else "%d FAILED" % bad); get_tree().quit()
