extends SceneTree
## t890: which switches of a material really give another shader program? Two materials that differ in one property, and whether the
## engine hands both the same shader. In an empty project (the level isn't needed), a few seconds:
##   godot --headless --path <empty project> -s look_rid.gd -- metallic_texture_channel roughness_texture_channel grow ..
## Material.inspect_native_shader_code() hands the shader's id to the group the editor's code window is in; here Catch is in it.
class Catch extends Node:
	var got: RID
	func _inspect_shader(r: RID) -> void: got = r
var _catch := Catch.new()

func _program(m: Material) -> RID:
	_catch.got = RID()
	m.inspect_native_shader_code()
	for i in 2: await process_frame      # (the group call is a deferred one)
	return _catch.got

func _initialize() -> void:
	root.add_child(_catch); _catch.add_to_group("_native_shader_source_visualizer")
	await process_frame
	for p in OS.get_cmdline_user_args():
		var a := _material(); var b := _material()
		var was = b.get(p)
		if was is bool: b.set(p, not was)
		elif was is int: b.set(p, was + 1)
		else: print(p, ": not a switch"); continue
		var x := await _program(a); var y := await _program(b)
		print(p, ": ", "no answer" if not x.is_valid() else ("the same program" if x == y else "another program"))
	quit()

func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.normal_enabled = true; m.ao_enabled = true; m.emission_enabled = true; m.refraction_enabled = true; m.detail_enabled = true
	m.metallic_texture = GradientTexture2D.new()
	return m
