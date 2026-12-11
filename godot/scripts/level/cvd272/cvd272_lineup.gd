extends Node
## cvd272 lineup stills (`--cvd272-shots=<dir>`; run under xvfb with the compat renderer, `--no-bots --at=plaza`).
## Builds each world signal's states side by side 3 m in front of the game camera with the SAME materials (or the same
## colour/energy values) the game uses, lit by the level, hides Vesk/Dodger/HUD, and saves one PNG per sheet plus a
## JSON of where each swatch is on screen (the colour-blind simulation and sheets: /mnt/project-files/manager/cvd272/tools/).
const J_PATH := "SideJobs"
var dir := ""
var t := 0.0
var sheet := 0
var built: Array = []
var boxes := {}
var wait := 0
var SHEETS: Array = []
const D := 8.0          # metres in front of the lens (a usual fight distance)
const K := D / 3.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cvd272-shots="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)
	process_priority = 100000

static func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m
static func _emit(albedo: Color, em: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = albedo; m.emission_enabled = true; m.emission = em; m.emission_energy_multiplier = e
	return m
static func _add(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(c.r, c.g, c.b, a); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c
	return m

func _defs() -> Array:
	var C := preload("res://scripts/level/cvd272/cvd272.gd")
	var Look := preload("res://scripts/level/hazards/look.gd")
	var J = Game.main.get_node_or_null(J_PATH) if Game.main else null
	var col = null
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("systems/collectibles.gd"): col = n; break
	var pad_open: Material = J.mats.pad if J else _glow(Color(1, 0.82, 0.3), 2.5)
	var pad_done: Material = J.mats.pad_done if J else C.pad_done(_glow(Color(0.55, 1, 0.55), 2.0))
	# each sheet: rows of [signal, [[state, material, mesh kind], ...]]
	return [
		["sheet1", [
			["side-job pad", [["open", pad_open, "disc"], ["done", pad_done, "disc"]]],
			["crane magnet box lamp", [["ready", Look.mat(C.lamp("ready")), "ball"], ["firing", Look.mat(C.lamp("fire")), "ball"], ["cooling", Look.mat(C.lamp("cool")), "ball"]]],
			["chief beacon", [["idle", _emit(Color(1, 0.55, 0.1), Color(1, 0.55, 0.1), 3.0), "ball"], ["fan tell (reduced flash)", _emit(Color(1, 0.55, 0.1), C.chief_tell(), 4.0), "ball"], ["fan tell (strobe peak)", _emit(Color(1, 0.55, 0.1), C.chief_tell(), 12.0), "ball"]]],
		]],
		["sheet2", [
			["crane rail glow", [["locked", _emit(Color.BLACK, Color(1, 0.19, 0.19), C.lock_e()), "bar"], ["open", _emit(Color.BLACK, Color(1, 0.7, 0.23), 7.0), "bar"], ["open (reduced flash)", _emit(Color.BLACK, Color(1, 0.7, 0.23), 5.0), "bar"]]],
			["hornet aim line", [["charging", _add(Color(1, 0.15, 0.1), 0.45), "beam"], ["locked", _add(Color(1, 0.9, 0.6), 0.9), "beam"]]],
			["pickups", [["lucky washer", col.washer_mat if col else _glow(Color(1, 0.78, 0.25), 1.0), "coin"], ["pink slip page", col.page_mat if col else _glow(Color(1, 0.62, 0.78), 1.2), "card"]]],
		]],
		["sheet3", [
			["wayfinding", [["objective beacon gem", _flat(Color(1.0, 0.82, 0.3)), "ball"], ["Dodger Ping ring", _add(Color(0.62, 1.0, 0.35), 0.9), "ring"]]],
			["crane face", [["weak point (pinged)", Look.mat("glow:#9eff59:6"), "bar"], ["eye", _emit(Color.BLACK, Color(1, 0.16, 0.16), 3.0), "ball"], ["cab glow", _emit(Color.BLACK, Color(1, 0.5, 0.15), 2.0), "ball"]]],
			["roller", [["eye", _emit(Color.BLACK, Color(1, 0.16, 0.08), 5.0), "ball"], ["fuse flash", _emit(Color.BLACK, Color(1, 0.2, 0.1), 3.0), "ball"]]],
		]],
	]

func _mesh(kind: String) -> Mesh:
	match kind:
		"disc": var m := CylinderMesh.new(); m.top_radius = 0.28; m.bottom_radius = 0.28; m.height = 0.03; return m
		"ball": var m := SphereMesh.new(); m.radius = 0.16; m.height = 0.32; return m
		"bar": var m := BoxMesh.new(); m.size = Vector3(0.5, 0.15, 0.04); return m
		"beam": var m := CylinderMesh.new(); m.top_radius = 0.02; m.bottom_radius = 0.02; m.height = 0.55; return m
		"coin": var m := CylinderMesh.new(); m.top_radius = 0.16; m.bottom_radius = 0.16; m.height = 0.04; return m
		"card": var m := BoxMesh.new(); m.size = Vector3(0.24, 0.3, 0.02); return m
		"ring": var m := TorusMesh.new(); m.inner_radius = 0.17; m.outer_radius = 0.22; return m
	return BoxMesh.new()

func _build(def: Array) -> void:
	for n in built: if is_instance_valid(n): n.queue_free()
	built.clear(); boxes.clear()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var rows: Array = def[1]
	for ri in rows.size():
		var row: Array = rows[ri]
		var items: Array = row[1]
		var y := 0.85 - ri * 0.5
		var lab := Label3D.new(); lab.text = row[0]; lab.font_size = 28; lab.pixel_size = 0.0022; lab.outline_size = 8
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.top_level = true; add_child(lab); built.append(lab)
		lab.global_position = cam.global_transform * (Vector3(-1.35, y + 0.2, -3.0) * K); lab.pixel_size *= K
		for ii in items.size():
			var it: Array = items[ii]
			var mi := MeshInstance3D.new(); mi.mesh = _mesh(it[2]); mi.material_override = it[1]; mi.top_level = true
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi); built.append(mi)
			var p: Vector3 = cam.global_transform * (Vector3(-0.75 + ii * 0.85, y, -3.0) * K)
			mi.global_transform = Transform3D(cam.global_transform.basis.scaled(Vector3.ONE * K * 0.6), p)
			if it[2] == "disc" or it[2] == "coin": mi.rotate_object_local(Vector3.RIGHT, PI / 2 - 0.35)
			if it[2] == "ring": mi.rotate_object_local(Vector3.RIGHT, PI / 2)
			if it[2] == "beam": mi.rotate_object_local(Vector3.FORWARD, PI / 2)
			var sl := Label3D.new(); sl.text = it[0]; sl.font_size = 20; sl.pixel_size = 0.002; sl.outline_size = 6
			sl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sl.top_level = true; add_child(sl); built.append(sl)
			sl.global_position = p + cam.global_transform.basis.y * (-0.24 * K); sl.pixel_size *= K
			boxes["%s|%s" % [row[0], it[0]]] = [mi, it[2]]

func _process(dt: float) -> void:
	t += dt
	if t < 9.0 or Game.cam == null: return
	if SHEETS.is_empty() and sheet == 0:
		SHEETS = _defs()
		if Game.player: Game.player.visible = false
		for n in get_tree().root.find_children("*", "", true, false):
			if n.get_script() and String(n.get_script().resource_path).ends_with("systems/dodger.gd") and n.get("drone"): n.drone.visible = false
		if Game.hud: Game.hud.visible = false
		Game.cam.pitch = 0.05
	if wait > 0:
		wait -= 1
		if wait == 0:
			var vp := get_viewport()
			var img := vp.get_texture().get_image()
			var nm: String = SHEETS[sheet][0]
			img.save_png("%s/%s.png" % [dir, nm])
			var vs := vp.get_visible_rect().size
			var f := FileAccess.open("%s/%s.json" % [dir, nm], FileAccess.WRITE)
			# where each swatch is on screen now (the lens settles while the sheet waits)
			var cam: Camera3D = vp.get_camera_3d()
			var out := {}
			for k in boxes:
				var mi: MeshInstance3D = boxes[k][0]
				var sp := cam.unproject_position(mi.global_position)
				var ep := cam.unproject_position(mi.global_position + cam.global_transform.basis.x * 0.16 * K * 0.6)
				out[k] = [sp.x, sp.y, boxes[k][1], ep.x - sp.x]
			f.store_string(JSON.stringify({size = [vs.x, vs.y], img = [img.get_width(), img.get_height()], boxes = out}))
			print("[cvd272] saved ", nm, " ", img.get_size())
			sheet += 1
			if sheet >= SHEETS.size(): print("[cvd272] shots done"); get_tree().quit()
		return
	_build(SHEETS[sheet]); wait = 20
