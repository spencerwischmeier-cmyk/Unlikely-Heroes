extends Node
## wind225 frame strips (`--wind225-shots=<prefix>`, with --no-title --no-bots --no-cutscenes --no-capture, a real renderer
## (xvfb + opengl3), --fixed-fps 30). For Dock Plaza, the Roof Gardens and the Signal Mast it finds the busiest 16 m patch of
## swaying things (every shader wind225 patched, or would patch), stands a camera across the wind from it with a clear view,
## and saves 5 frames 0.5 s apart side by side: <prefix>_<spot>.png (each frame 640x360). Run once with --no-wind225 for the
## before strip. `--w225-spots=plaza,gardens` picks spots. Quits when done.

const W := preload("res://scripts/level/wind225/wind225.gd")
const SPOTS := { "plaza": ["plaza", "plaza_park"], "gardens": ["gardens", "hive_grove", "conservatory"], "mast": ["gallery", "mast_landing", "dish_deck", "mast_pylon"] }
## the patches the search found with wind225 on (kept fixed so a --no-wind225 run frames the same view)
const FIXED := { "plaza": Vector3(18.4, 2.5, 40.0), "gardens": Vector3(-65.9, 10.2, -64.8), "mast": Vector3(30.4, 15.3, -54.7) }
const FRAMES := 5
const GAP := 15          # physics frames between strip frames (0.5 s at 30 fps)
var prefix := "w225"
var only := []
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wind225-shots="): prefix = a.substr(16)
		if a.begins_with("--w225-spots="): only = a.substr(13).split(",")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(150)
	var L = Game.level
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	# what sways: every geometry whose material's shader moves with TIME in vertex() and is a wind family
	var pts: Array = []
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		var m: Material = (gi as GeometryInstance3D).material_override
		if m == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0: m = (gi as MeshInstance3D).mesh.surface_get_material(0)
		if m == null and gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh: m = (gi as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
		var code := (m as ShaderMaterial).shader.code
		if not (code.contains("wind225") or _family(code)): continue
		if gi is MultiMeshInstance3D:
			var g := gi as MultiMeshInstance3D
			var mm := g.multimesh
			var ma := mm.mesh.get_aabb()
			for i in mini(mm.instance_count, 4000):     # a real renderer reads the instances back
				pts.append([(g.global_transform * mm.get_instance_transform(i) * ma).get_center(), 0.15])
		else:
			pts.append([((gi as Node3D).global_transform * (gi as GeometryInstance3D).get_aabb()).get_center(), 1.0])
	cam = Camera3D.new(); cam.fov = 55.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	for spot in SPOTS:
		if not only.is_empty() and not only.has(spot): continue
		var best := _best(L, SPOTS[spot], pts)
		if FIXED.has(spot): best = { n = best.get("n", 0), c = FIXED[spot] }   # same view for the before and after runs
		if best.is_empty(): print("[wind225] no swaying patch found for ", spot); continue
		_place(best.c)
		await _frames(30)
		var strip := Image.create(640 * FRAMES, 360, false, Image.FORMAT_RGB8)
		for f in FRAMES:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(640 * f, 0))
			await _frames(GAP)
		strip.save_png("%s_%s.png" % [prefix, spot])
		print("[wind225] strip %s at %s (%d swaying pieces in view patch) -> %s_%s.png" % [spot, (best.c as Vector3).snapped(Vector3.ONE * 0.1), best.n, prefix, spot])
	get_tree().quit()

func _family(code: String) -> bool:
	for fam in W.FAMILIES:
		var ok := true
		for t in W.FAMILIES[fam][0]: if not code.contains(t): ok = false; break
		if ok: return true
	return false

## the 16 m cell with the most swaying pieces on these islands
func _best(L, isls: Array, pts: Array) -> Dictionary:
	var cells := {}
	for e: Array in pts:
		var p: Vector3 = e[0]
		var inside := false
		for isl in isls:
			if not L.islands.has(isl): continue
			var r: Rect2 = (L.islands[isl] as Rect2).grow(6.0)
			if r.has_point(Vector2(p.x, p.z)) and absf(p.y - float(L.heights.get(isl, 0.0))) < 14.0: inside = true; break
		if not inside: continue
		var k := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
		if not cells.has(k): cells[k] = []
		cells[k].append(e)
	var best := {}
	for k in cells:
		var wsum := 0.0
		var c := Vector3.ZERO
		for e: Array in cells[k]: wsum += e[1]; c += e[0] * e[1]
		if best.is_empty() or wsum > best.w:      # separate meshes count fully, multimesh instances a little
			best = { n = cells[k].size(), w = wsum, c = c / wsum }
	return best

## a camera across the wind from the patch (so the lean reads sideways), 12-18 m off, a little above, with a clear view
func _place(c: Vector3) -> void:
	var d := W.dir()
	var side := Vector3(-d.y, 0, d.x)
	var space := get_viewport().world_3d.direct_space_state
	var best_p := c + side * 9.0 + Vector3(0, 2.2, 0)
	var best_s := -1.0
	for sgn: float in [1.0, -1.0]:
		for dist: float in [7.0, 9.0, 11.0]:
			for up: float in [1.2, 2.2, 3.5]:
				for tilt: float in [0.0, 0.35, -0.35]:
					var off := (side * sgn).rotated(Vector3.UP, tilt) * dist + Vector3(0, up, 0)
					var p := c + off
					var q := PhysicsRayQueryParameters3D.create(p, c + Vector3(0, 0.8, 0))
					var h := space.intersect_ray(q)
					var clear := h.is_empty() or (h.position as Vector3).distance_to(c) < 2.5
					var score := (1.0 if clear else 0.0) * 10.0 - absf(dist - 9.0) * 0.1 - absf(up - 2.2) * 0.1
					if score > best_s: best_s = score; best_p = p
	cam.global_position = best_p
	cam.look_at(c + Vector3(0, 0.8, 0))
