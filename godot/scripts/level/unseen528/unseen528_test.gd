extends Node
## unseen528 check (`--unseen528-test`, headless, with `--no-title --no-bots --no-cutscenes`): on PC the vent steam and the
## container yard's smoke wear the billows and the arena's big stacks do not; off and on phones nothing does.
const U := preload("res://scripts/level/unseen528/unseen528.gd")

func _ready() -> void:
	for i in 3: await get_tree().process_frame
	var all := 0; var steam := 0; var smoke := 0; var arena := 0; var worn := 0; var wrong := []
	for p: CPUParticles3D in Game.level.find_children("*", "CPUParticles3D", true, false):
		all += 1
		var w := p.material_override as StandardMaterial3D
		if w and w.albedo_texture and w.albedo_texture.resource_path == U.SHEET: worn += 1
		if p.amount != 14 or not (is_equal_approx(p.lifetime, 2.6) or is_equal_approx(p.lifetime, 5.0)): continue
		var m := p.material_override as StandardMaterial3D
		if m == null or not p.mesh is QuadMesh: continue
		var big: bool = is_equal_approx(p.lifetime, 5.0) and p.initial_velocity_max > 4.0
		if big: arena += 1
		elif is_equal_approx(p.lifetime, 5.0): smoke += 1
		else: steam += 1
		if (m.particles_anim_h_frames == 2) != (U.wanted() and not big): wrong.append(p.global_position.snapped(Vector3.ONE * 0.1))
	# phones scale the counts, so the look is told by its picture there
	var good: bool = wrong.is_empty() and all > 20 and (worn == steam + smoke and steam >= 1 if U.wanted() else worn == 0)
	print("[unseen528-test] %s: %d steam, %d yard smoke, %d arena stacks left alone, %d of %d emitters wear it, wrong: %s (on=%s)" % ["ALL PASS" if good else "FAILED", steam, smoke, arena, worn, all, wrong, U.wanted()])
	get_tree().quit(0 if good else 1)
