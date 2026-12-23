extends Node
## spawn304 (2026-12-12): enemy spawns cost nothing on the frame. `--no-spawn304` = all off.
## Measured with spawn304_log.gd (`--spawn304-log`, every main.spawn_bot timed, per kind and per wave):
##   - the spawn code itself is small once the model file is in memory (1-3 ms a bot, 4-6 ms a Work Crew or the Crew
##     Chief, on the 4-core cloud box; a PC is several times faster). Per-kind pools would save under a millisecond
##     and would move each bot's random rolls (variant, blink, pace) to another moment, so there are none.
##   - KEEP   the enemy model files were only held while a bot using them was alive (and by spike294's PC-only
##            threaded prewarm). On phones / web, and after each wave died, the next wave loaded roller.glb /
##            hornet.glb again inside spawn_bot: ~100 ms in the spawn frame (cloud). scene(path) loads a model once
##            and keeps it for the session (the crew's barricade and riveter too: the barricade was loaded the first
##            time a crew hammered one up, mid-fight).
##   - WARM   (PC renderer only) the first time each enemy look is drawn, the GPU builds its pipelines. A small
##            off-screen SubViewport draws one of each enemy look (models with their flash / rim material copies,
##            eye, plate, rivet, prop and cable materials, the barricade) for a few frames while the level is still
##            loading, far below the level where no camera looks, then frees it. Nothing the player sees changes.
##            Headless has no GPU, so this one can't be measured on the cloud box. `--s304-warm-log` prints it.
static var ON := not OS.get_cmdline_user_args().has("--no-spawn304")
static var _scenes := {}

## a model scene, loaded once and kept (with spawn304 off: a plain load, as before)
static func scene(path: String) -> PackedScene:
	if not ON: return load(path)
	var s = _scenes.get(path)
	if s == null:
		s = load(path); _scenes[path] = s
	return s

const MODELS := ["res://models/roller.glb", "res://models/hornet.glb", "res://models/crew_roller.glb"]
const EXTRA := ["res://models/chars/crew_riveter.glb", "res://models/chars/crew_barricade.glb", "res://models/crew_barricade.glb"]

static func paths() -> Array:
	var out: Array = []
	for p in MODELS: out.append(Model54.path(p))
	for p in EXTRA: if ResourceLoader.exists(p): out.append(p)
	return out.filter(func(p): return ResourceLoader.exists(p))

# ---------------------------------------------------------------- WARM (a node on the level, PC renderer only)
var _log := OS.get_cmdline_user_args().has("--s304-warm-log")
var _todo: Array = []
var _t0 := 0
var _vp: SubViewport
var _w307 := 0
var _w307_us := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	_todo = paths()
	for p in _todo: preload("res://scripts/level/o838/o838.gd").ask(p)   # (already cached / requested by spike294: returns at once)
	_run()

func _run() -> void:
	# wait for the files on worker threads (spike294 asked for most of them already)
	while true:
		var left := 0
		for p in _todo:
			if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: left += 1
		if left == 0: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for p in _todo:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED: _scenes[p] = ResourceLoader.load_threaded_get(p)
	var tb := Time.get_ticks_usec()
	_build()
	if _log: print("[spawn304] warm view build: %.1f ms on the main thread (warm307's part %.1f ms)" % [(Time.get_ticks_usec() - tb) / 1000.0, _w307_us / 1000.0])
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if _log: print("[spawn304] warm: %d models drawn off screen, %d ms after the level build" % [_scenes.size(), Time.get_ticks_msec() - _t0])
	if _w307 > 0 and (_log or OS.get_cmdline_user_args().has("--w307-tour")): print("[warm307] warm: %d effect looks drawn off screen" % _w307)
	if is_instance_valid(_vp) and OS.get_cmdline_user_args().has("--w307-snap"): _vp.get_texture().get_image().save_png("user://w307_warm_view.png")   # warm307 test: what the warm view drew
	if is_instance_valid(_vp): _vp.queue_free()
	queue_free()

func _build() -> void:
	_vp = SubViewport.new(); _vp.size = Vector2i(96, 96); _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = false    # the level's world: its sun, sky and environment, so the same pipeline variants
	add_child(_vp)
	var root := Node3D.new(); root.position = Vector3(0, -3000, 0); _vp.add_child(root)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.0, 6.0); cam.current = true; cam.far = 30.0
	root.add_child(cam)
	var x := -4.0
	for p in _scenes:
		var ps: PackedScene = _scenes[p]
		if ps == null: continue
		var m: Node3D = ps.instantiate()
		m.position = Vector3(x, 0, 0); x += 1.6
		root.add_child(m)
		_flash_copies(m)
	# the procedural pieces' materials (enemy.gd add_eye / add_prop, the plated roller's plates and rivets, the drop cable)
	var mats: Array = []
	var eye := StandardMaterial3D.new(); eye.albedo_color = Color(0.3, 0.05, 0.02); eye.emission_enabled = true; eye.emission = Color(1, 0.16, 0.08); eye.emission_energy_multiplier = 5.0; eye.roughness = 0.2
	preload("res://scripts/level/eye509/eye509.gd").lens(eye, SphereMesh.new())     # eye509: the lens picture is part of the material enemies really use
	mats.append(eye)
	var prop := StandardMaterial3D.new(); prop.albedo_color = Color(0.6, 0.62, 0.66); prop.metallic = 0.85; prop.roughness = 0.45
	prop.emission_enabled = true; prop.emission = Color.WHITE; prop.emission_energy_multiplier = 0.0
	mats.append(prop)
	var plate := StandardMaterial3D.new(); plate.albedo_color = Color(0.6, 0.64, 0.7); plate.metallic = 0.55; plate.roughness = 0.4
	plate.emission_enabled = true; plate.emission = Color.WHITE; plate.emission_energy_multiplier = 0.0
	mats.append(plate)
	var rivet := StandardMaterial3D.new(); rivet.albedo_color = Color(0.85, 0.68, 0.3); rivet.metallic = 0.9; rivet.roughness = 0.3
	mats.append(rivet)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.22, 0.23, 0.25); steel.metallic = 0.8; steel.roughness = 0.4
	mats.append(steel)
	var tw := Time.get_ticks_usec()
	_w307 = preload("res://scripts/level/warm307/warm307.gd").add(root)
	_w307_us = Time.get_ticks_usec() - tw   # warm307: the effects' looks in the same view
	var meshes: Array = [SphereMesh.new(), CylinderMesh.new(), BoxMesh.new(), TorusMesh.new()]
	var y := 2.0
	for mt in mats:
		var xx := -3.0
		for me in meshes:
			var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = mt; mi.position = Vector3(xx, y, 0); mi.scale = Vector3.ONE * 0.4
			root.add_child(mi); xx += 1.0
		y += 0.5

## enemy.gd _collect: each bot draws its own copy of the model's materials with emission on (for the hit flash)
## and the rim124 rim. The same copies here, so the first bot's look is already built.
func _flash_copies(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is StandardMaterial3D and not (m as StandardMaterial3D).emission_enabled:
					var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					c.emission_enabled = true; c.emission = Color.WHITE; c.emission_energy_multiplier = 0.0
					preload("res://scripts/level/rim124/rim124.gd").bot(c)
					mi.set_surface_override_material(s, c)
	for c in n.get_children(): _flash_copies(c)
