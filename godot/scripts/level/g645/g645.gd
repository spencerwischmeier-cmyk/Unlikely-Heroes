extends RefCounted
## g645 (`--no-g645`, PC only): the bots' finish up close. Their paint, dark plates and bare edges all shone alike and lay on one smooth
## skin, so a scraped yellow shell looked printed. art/enemies/g645.py bakes two pictures a body from the paint and shape already there:
## paint stands proud where it has chipped, with shallow dents, scratches and grime that breaks up the shine; dark plates are rough
## castings, bare edges are brushed, seams sit in soft shade. Colors, metal, eyes, bodies, outlines and hitboxes are unchanged, no draw
## calls added. The Plated Roller's plates: see plates().
## Needs seam501 (the mended roller and work crew bodies the pictures were made for).
const PIC := "res://models/citizens/looks/g645_%s_%s.webp"
const KINDS := ["roller", "crew_roller", "hornet"]
const G1146 := preload("res://scripts/level/g1146/g1146.gd")
const S501 := preload("res://scripts/level/seam501/seam501.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g645") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the materials stay loaded, or a second level load would bring the old finish back

static func warm() -> void:
	preload("res://scripts/level/g1035/g1035.gd").warm()
	if not ON or not S501.ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec()
	for k: String in KINDS:
		var p := "res://models/%s.glb" % k
		if not ResourceLoader.exists(p) or not ResourceLoader.exists(PIC % [k, "normal"]) or not ResourceLoader.exists(PIC % [k, "orm"]): continue
		var n := (load(p) as PackedScene).instantiate()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi.mesh.surface_get_material(0) as BaseMaterial3D
			if m == null or m in _keep: continue
			_keep.append(m); finish(k, m)
		n.free()
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--g645-log"): print("[g645] %d materials finished in %.1f ms" % [_keep.size(), (Time.get_ticks_usec() - t0) / 1000.0])

static func finish(k: String, m: BaseMaterial3D) -> void:
	var orm: Texture2D = load(_pic(k, "orm"))
	m.normal_enabled = true; m.normal_texture = load(_pic(k, "normal")); m.normal_scale = 1.0
	if G1146.picture(k, "color") != "": m.albedo_texture = load(G1146.picture(k, "color"))
	m.roughness_texture = orm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = 1.0
	m.metallic_texture = orm; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 1.0
	m.ao_enabled = true; m.ao_texture = orm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.ao_light_affect = 0.3

## g1146: the crew's pictures with their wheel hubs painted anew
static func _pic(k: String, which: String) -> String:
	var p := G1146.picture(k, which)
	return p if p != "" else PIC % [k, which]

## the Plated Roller's bolted-on steel (enemy_roller.gd _build_plates): beaten steel instead of one flat pale color, the round plates
## pressed with a groove inside a rolled rim, rivet heads instead of gold marbles, and set 3 cm further out so the shell's red trim
## no longer cuts through them. The same plates in the same places; nothing here can be hit by itself.
const MEAN_TONE := 0.88
static func plates(list: Array, mat: StandardMaterial3D) -> void:
	if not ON or not ResourceLoader.exists(PIC % ["steel", "color"]): return
	var c := mat.albedo_color / MEAN_TONE
	mat.albedo_color = Color(c.r, c.g, c.b); mat.albedo_texture = load(PIC % ["steel", "color"])
	mat.normal_enabled = true; mat.normal_texture = load(PIC % ["steel", "normal"]); mat.normal_scale = 0.55
	mat.roughness_texture = load(PIC % ["steel", "rough"]); mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; mat.roughness = 1.0
	mat.uv1_triplanar = true; mat.uv1_world_triplanar = false; mat.uv1_scale = Vector3.ONE * 2.2
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for pl: MeshInstance3D in list:
		if pl.get_child_count() == 0: continue      # the brow and cheek plates have no rivets, and rounded edges already
		pl.mesh = _shape("plate"); pl.position *= 1.05
		for r in pl.get_children(): if r is MeshInstance3D: r.mesh = _shape("rivet"); r.position.y = 0.034

static var _shapes := {}
static func _shape(k: String) -> Mesh:
	if not _shapes.has(k):
		var line: Array[Vector2] = []
		if k == "plate":      # 0.34 across the back, 0.30 at the rim, 0.07 thick, a groove pressed in behind the rim
			line = [Vector2(0, 0.034), Vector2(0.236, 0.034), Vector2(0.244, 0.030), Vector2(0.250, 0.021), Vector2(0.260, 0.021), Vector2(0.266, 0.030), Vector2(0.276, 0.035), Vector2(0.292, 0.033), Vector2(0.301, 0.026),
				Vector2(0.332, -0.024), Vector2(0.338, -0.030), Vector2(0.334, -0.035), Vector2(0, -0.035)]
		else:                 # a washer and a low dome
			line = [Vector2(0, 0.024)]
			for i in range(1, 7):
				var a := PI * 0.5 * i / 6.0
				line.append(Vector2(sin(a) * 0.027, 0.003 + cos(a) * 0.021))
			line.append_array([Vector2(0.037, 0.003), Vector2(0.040, 0.0), Vector2(0.040, -0.004), Vector2(0, -0.004)])
		_shapes[k] = preload("res://scripts/level/kit511/kit511.gd")._lathe(line)
	return _shapes[k]
