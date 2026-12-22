extends RefCounted
## yard526 (`--no-yard526` = off; PC only, nothing changes on phones or the web): the four long yard walls of the Junkyard
## (level_skyharbor.gd _build_junkyard). The retrofit pass leaves out anything over 26 m, so the two 32 m walls kept the raw base
## material, and from the scrap heap and hull dock side all four read as one dark slab. They now wear a scrap fence's surface: separate
## sheets, corrugated, flat or boarded, each with its own faded paint and wear, under a steel cap rail. Same boxes, places, colliders.
const JR := preload("res://scripts/level/areas/y_junk_retrofit.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-yard526")

## called before the retrofit pass, so the walls are ours by the time it looks
static func build(L) -> void:
	if not ON or Device.tier() != "pc" or Device.lite(): return
	var m: ShaderMaterial
	var n := 0
	for c in L.find_children("*", "MeshInstance3D", true, false):   # (the area pass has moved them under Spread_junk)
		var mi := c as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh): continue
		var s: Vector3 = (mi.mesh as BoxMesh).size
		if absf(s.x - 0.8) > 0.001 or absf(s.y - 2.5) > 0.001 or s.z < 7.0 or absf(absf(mi.position.x) - 18.4) > 0.05: continue
		if m == null:
			m = ShaderMaterial.new(); m.shader = preload("res://scripts/level/yard526/yard526.gdshader")
			m.set_shader_parameter("pit_nrm", JR.JK._pit_tex())
			m.set_shader_parameter("wood", 0.0); m.set_shader_parameter("rust", 0.6)   # hitsurf381 reads these: shots ring as metal
		mi.mesh = JR._chamfer_box(s)
		mi.material_override = m
		n += 1
	if OS.get_cmdline_user_args().has("--scatter-log"): print("[yard526] %d walls" % n)
