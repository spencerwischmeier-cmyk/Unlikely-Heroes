extends Node
## swim579 test (`--swim579-test`, headless): after swim579 has looked at the level, watches it for 8 s and lists every
## piece that moves while its pattern is still placed by world position. Exit 0 = none (pieces in view may still wait).
const S := preload("res://scripts/systems/swim579.gd")
const SCANS := 5
const SEEN := 0.05            # m between two scans: a slide smaller than this is not seen
var t := 0.0; var n := 0
var at := {}; var seen := {}; var name_of := {}

func _process(dt: float) -> void:
	if get_parent().on and get_parent().looks < S.LOOKS: return     # (the walk must be over)
	t += dt
	if t < (0.0 if get_parent().on else 15.0) + n * 1.6: return
	n += 1
	for m: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var id := m.get_instance_id()
		if at.has(id) and S.moved(at[id], m.global_transform, SEEN) and (S.needs(m) or _other(m) != ""):
			seen[id] = seen.get(id, 0) + 1
			name_of[id] = "%s%s size %s" % [_other(m), str(m.get_path()).replace("/root/", ""), m.get_aabb().size.snappedf(0.1)]
		at[id] = m.global_transform
	if n < SCANS: return
	var left := 0
	var sys := get_parent()
	for id: int in seen:
		if seen[id] < 2: continue
		var how := "waits" if id in sys.due else "other" if (name_of[id] as String).begins_with("(") else "STILL SWIMS"
		if how == "STILL SWIMS": left += 1
		print("[swim579] %s %s" % [how, name_of[id]])
	print("[swim579] test %s: %d changed, %d wait, %d still swim" % ["PASS" if left == 0 else "FAIL", sys.done, sys.due.size(), left])
	set_process(false)
	get_tree().quit(0 if left == 0 else 1)

## a shader with a world position that swim579 does not know (told, not failed: it may feed wind or fades, not a pattern)
func _other(m: MeshInstance3D) -> String:
	if S.needs(m) or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return ""
	for i in (1 if m.material_override else S.surfaces(m)):
		var a := (m.material_override if m.material_override else m.get_active_material(i)) as ShaderMaterial
		if a and a.shader and a.shader.code.contains(S.AT):
			var u := RegEx.create_from_string("uniform [^:=;]+").search(a.shader.code)
			return "(other shader %s %s) " % [a.shader.resource_path.get_file(), u.get_string() if u else ""]
	return ""
