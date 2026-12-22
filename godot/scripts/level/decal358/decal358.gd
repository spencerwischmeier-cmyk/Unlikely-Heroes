extends Node
## decal358 (`--no-decal358` = off): decals lie flush and never stretch or smear. Census + audit: decal358_audit.gd, decal358_probe.gd.
## What was wrong (PC / Forward+, where Decal nodes are drawn; the compat renderer draws none and keeps its flat quads):
##  - A Decal projects onto EVERYTHING inside its box. The floor stains, rugs, tyres and lettering (ground.gd) had a box 0.5 m
##    tall: crates, rails and wall feet inside it got paint on their sides. The scorch marks (chaos.gd: fires, the arena) had a
##    box up to 6 m tall and no normal fade: a fire by a wall painted the wall, the props and whoever stood in it.
##  - Boxes were not placed on the real floor: a rug on a floor a few cm off its box drew only partly or not at all.
##  - Every decal had cull mask "all", so Vesk, bots, Dodger and citizens standing on a stain wore it.
## Fix, using only the existing decals (nothing added):
##  - FLOOR  7x7 rays find the floor under each footprint; the box is cut down to a slab hugging it (-4 cm .. +10 cm around the
##           level floor samples). A step, wall or prop above it falls outside the box, so no smear; an edge cuts clean.
##  - NORMAL fade raised to 0.55 everywhere (scorch had none): slopes and faces fade out instead of being streaked.
##  - CULL   decals get layer 1 only; character meshes (skinned meshes, anything under a CharacterBody3D, bots, the player) move from
##           layer 1 to layer 19 (cameras and lights see all layers, so they look and cast shadows the same).
##  - Decals made later (a fire starting, the arena scorch) are caught as they enter the tree.
## `--decal358-log` prints what it did. Only on renderers that draw Decal nodes (not gl_compatibility).
const A := preload("res://scripts/level/decal358/decal358_audit.gd")
## render layer map (grep of layers / cull_mask / light_cull_mask): layer 1 everything; layer 20 (1<<19) = cutscene rig lights
## (movie_set.gd CHAR_LAYER, cutscenes.gd _tag) AND perf40's vault lamp (VAULT_LAYER); nothing else sets layers. Layer 19 is free.
const L498 := preload("res://scripts/level/load498/load498.gd")
const CHAR_LAYER := 1 << 18
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const NORMAL_FADE := 0.55
const LO := 0.04
const HI := 0.10
const MIN_Y := 0.16

var _a := OS.get_cmdline_user_args()
var log_on := _a.has("--decal358-log")
var stats := { decals = 0, slabbed = 0, scorch = 0, nofloor = 0, chars = 0, ms = 0 }
var _done := {}
var _up := false
var started := false       # (read by load498_stains.gd)
## compat draws no Decal nodes: the boxes (and layers) don't matter there; headless uses the dummy renderer and is treated like PC so the probe can measure
static func active() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility" or OS.get_cmdline_user_args().has("--decal358-force")

func _ready() -> void:
	if not active(): return
	if _a.has("--load498-stains"): add_child(preload("res://scripts/level/load498/load498_stains.gd").new())
	const L501 := preload("res://scripts/level/load501/load501.gd")
	var early := 0.3 if L498.ON and L501.ON else 0.0       # load501: look for the characters a little earlier, over a few frames
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0 - early): return
	if not is_inside_tree(): return
	var ds: Array = []
	var chars: Array = []
	if early > 0.0:
		get_tree().node_added.connect(_added)
		var found: Variant = await L501.all(Game.level, "Decal", self)
		if found == null: return
		ds = found
		found = await L501.all(Game.main if Game.main else Game.level, "MeshInstance3D", self)
		if found == null: return
		var ts := Time.get_ticks_usec()
		for m in found:
			if L498.due(ts):
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				ts = Time.get_ticks_usec()
			if is_instance_valid(m) and _is_char(m as MeshInstance3D): chars.append(m)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var t0 := Time.get_ticks_msec()
	started = true
	if L498.ON:       # load498: characters leave the stains' layer in one frame, as before; only the boxes go on a few ms a frame
		if early == 0.0:
			get_tree().node_added.connect(_added)
			ds = Game.level.find_children("*", "Decal", true, false)
		ds = ds.filter(func(d): return is_instance_valid(d) and d.is_inside_tree())
		ds.append_array(_new.filter(func(d): return is_instance_valid(d) and d.is_inside_tree() and not ds.has(d)))
		for d in ds: (d as Decal).cull_mask = 1
		_boxes = true
		if early == 0.0: _chars(Game.main if Game.main else Game.level)       # (the level is under it)
		else: for m in chars: if is_instance_valid(m): _char_mesh(m as MeshInstance3D)
		if log_on: print("[decal358] characters %d ms, %d meshes; %d stains" % [Time.get_ticks_msec() - t0, stats.chars, ds.size()])
		var cam := get_viewport().get_camera_3d()
		if cam:                                              # nearest boxes first
			var c := cam.global_position
			var far := {}
			for d in ds: far[d.get_instance_id()] = (d as Decal).global_position.distance_squared_to(c)
			ds.sort_custom(func(x, y): return far[x.get_instance_id()] < far[y.get_instance_id()])
		if early > 0.0 and not await preload("res://scripts/level/flake265/flake265.gd").wait(self, early): return    # (the boxes no sooner than before)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var t := Time.get_ticks_usec()
		for d in ds:
			if L498.due(t):
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				t = Time.get_ticks_usec()
			if is_instance_valid(d) and (d as Node).is_inside_tree(): _fix(d as Decal)
	else:
		for d in Game.level.find_children("*", "Decal", true, false): _fix(d as Decal)
		_chars(Game.level)
		_chars(Game.main if Game.main else Game.level)
		get_tree().node_added.connect(_added)
	_up = true
	if _a.has("--decal358-layerlog"): _layerlog()
	stats.ms = Time.get_ticks_msec() - t0
	if log_on: print("[decal358] ", stats)

var _boxes := false       # load501: a stain made while the characters are being looked up joins the list
var _new: Array = []
func _added(n: Node) -> void:
	if n is Decal:
		if L498.ON and not _boxes: _new.append(n)
		else: _later.call_deferred(n)
	elif n is MeshInstance3D: _char_mesh(n as MeshInstance3D)

func _later(d: Decal) -> void:
	if preload("res://scripts/level/press561/press561.gd").ON:      # press561: a few in the same frame, as before; the floor dressing's 440 a few ms a frame, those near Vesk first
		var f := Engine.get_physics_frames() + Engine.get_process_frames()
		if f != _mf:      # (what stands on the floor at this moment counts, not the props that go up while the stain waits)
			_mf = f; var o := Object.new(); _mark = o.get_instance_id(); o.free()
		if is_instance_valid(d): d.set_meta(&"m561", _mark); _q.append(d)
		if not _qrun: _qrun = true; _flush.call_deferred()      # (after the others deferred in this frame have joined)
		return
	if is_instance_valid(d) and d.is_inside_tree(): _fix(d)

var _q: Array = []
var _qrun := false
var _mark := 0
var _mf := -1
func _flush() -> void:
	while true:
		_q = _q.filter(func(d): return is_instance_valid(d) and d.is_inside_tree())
		if _q.size() > 40 and Game.player != null:
			var c: Vector3 = Game.player.global_position
			var far := {}
			for d in _q: far[d.get_instance_id()] = (d as Decal).global_position.distance_squared_to(c)
			_q.sort_custom(func(x, y): return far[x.get_instance_id()] > far[y.get_instance_id()])
		var t := Time.get_ticks_usec()
		while not _q.is_empty():
			_fix(_q.pop_back())
			if preload("res://scripts/level/press561/press561.gd").due(t, 5.0): break
		if _q.is_empty(): break
		await get_tree().process_frame
		if not is_inside_tree(): return
	_qrun = false

# ------------------------------------------------------------------ decal boxes
func _fix(d: Decal) -> void:
	if d == null or _done.has(d.get_instance_id()): return
	_done[d.get_instance_id()] = true
	stats.decals += 1
	var sp := d.get_world_3d().direct_space_state
	var scorch := d.size.y > 1.0                      # chaos.gd's burn marks: a 3-6 m tall box
	d.normal_fade = maxf(d.normal_fade, NORMAL_FADE)
	d.cull_mask = 1
	var up := d.global_transform.basis.y.normalized()
	var fl := A.decal_floor(sp, d, int(d.get_meta(&"m561", 0)))
	var hs: Array = fl.h; var nys: Array = fl.ny
	var med := A.floor_level(hs, nys, 0.5 if scorch else 0.0)
	var nup := 0
	for i in hs.size():
		if not is_nan(hs[i]) and nys[i] > 0.9: nup += 1
	if is_nan(med) or nup < hs.size() * 0.15:
		stats.nofloor += 1
		if scorch:                                     # no collider floor found: the fire stood 0.5 m above the box centre
			d.global_position += up * 0.5
			d.size.y = 1.0
			stats.scorch += 1
		return
	var lo := INF; var hi := -INF
	for i in hs.size():
		if not is_nan(hs[i]) and nys[i] > 0.9 and absf(hs[i] - med) <= 0.1: lo = minf(lo, hs[i]); hi = maxf(hi, hs[i])
	lo -= LO; hi += HI
	if hi - lo < MIN_Y: hi = lo + MIN_Y
	d.global_position += up * ((lo + hi) * 0.5)
	d.size.y = hi - lo
	d.upper_fade = 0.2; d.lower_fade = 0.2
	stats.slabbed += 1
	if scorch: stats.scorch += 1

# ------------------------------------------------------------------ characters never wear a floor stain
func _chars(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false): _char_mesh(m as MeshInstance3D)

func _char_mesh(m: MeshInstance3D) -> void:
	# hidden just now (lens_hide.gd, crowd123, fix142 take it off every layer): marked, so set_layers brings it back off the
	# stains' layer; it was skipped before and wore every stain from then on
	if m.layers == 0:
		if _is_char(m): m.set_meta(&"d358", true)
		return
	if m.layers & 1 == 0 or m.layers & (1 << 19) != 0: return      # (hidden by a lens system, or already a cutscene actor: leave it)
	if not _is_char(m): return
	LH.set_layers(m, (m.layers & ~1) | CHAR_LAYER)    # cam146's safe path (Godot 4.7 light-pairing crash on a bare layers change)
	stats.chars += 1

func _is_char(m: MeshInstance3D) -> bool:
	var is_c := m.skin != null
	var p: Node = m.get_parent()
	var k := 0
	while not is_c and p != null and k < 7:
		if p is Skeleton3D or p is CharacterBody3D or p.is_in_group("bots") or p.is_in_group("player"): is_c = true
		p = p.get_parent(); k += 1
	return is_c

## dev: `--decal358-layerlog` prints, once a second, how many character meshes carry each layers value (cutscene actors show bit 19 as well)
func _layerlog() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	while is_inside_tree():
		await get_tree().create_timer(1.0, true, false, true).timeout
		var c := {}
		for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.layers & (CHAR_LAYER | (1 << 19)) != 0: c[mi.layers] = int(c.get(mi.layers, 0)) + 1
		var fx := ""
		for l in get_tree().root.find_children("*", "OmniLight3D", true, false):
			if (l as OmniLight3D).light_cull_mask == (1 << 19): fx += "rig "
		print("[decal358-layers] ", c, " ", fx.strip_edges().split(" ").size() if fx != "" else 0, " rig lights on layer 20")
