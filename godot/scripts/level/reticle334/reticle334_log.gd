extends Node
## reticle334: crosshair contrast logger (`--reticle334-log=<dir>/<tag>`, run under xvfb, GL compatibility).
## In a fight (`--enemy-test=zone --story-from=<zone> --et-bot`) it takes a sample every `--reticle334-every` s
## (default 4), `--reticle334-n` samples (default 14). The first two look into the sky, the second of them at the
## sun. For each sample the game pauses and the logger grabs a crop round the reticle:
##   bg    the frame with the crosshair hidden (scene + the rest of the HUD)
##   bare  the frame with the whole HUD hidden (scene only): a HUD panel or subtitle under the reticle = bg != bare
##   idle  the reticle as it is
##   hit   the hit marker
##   kill  the kill marker and burst
##   glance an armour glance (a shot the plating blocked)
## It prints one "[r334] sample" line per sample with the meta: zone, weapon, aim distance or sky, reticle alpha,
## subtitle/prompt up. tools/r334_score.py scores the crops (contrast of the reticle's strokes against what is
## behind them, per CVD simulation; hit vs kill vs glance told apart). `--reticle334-quit` quits when done.

var prefix := "/tmp/r334/x"
var n := 14
var every := 4.0
var hud: Node = null
var et: Node = null
var taken := 0
var next_t := 3.0
var clock := 0.0
var busy := false
const CROP := 220

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reticle334-log="): prefix = a.get_slice("=", 1)
		elif a.begins_with("--reticle334-n="): n = int(a.get_slice("=", 1))
		elif a.begins_with("--reticle334-every="): every = float(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(prefix.get_base_dir())

func _process(dt: float) -> void:
	if busy: return
	if hud == null: hud = Game.hud
	if hud == null or Game.player == null or Game.story == null: return
	if not (Game.story.active and Game.story.alive.size() > 0) and get_tree().get_nodes_in_group("boss").is_empty(): return
	var m: Node = Game.main.get_node_or_null("Menus")
	if m and str(m.state) != "": return
	if get_tree().paused: return
	if Game.combat and Game.combat.hull < Game.combat.max_hull: Game.combat.hull = Game.combat.max_hull
	clock += dt
	if clock < next_t: return
	next_t = clock + every
	_sample()

func _sun_dir() -> Vector3:
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if (l as DirectionalLight3D).visible and (l as DirectionalLight3D).light_energy > 0.3:
			return (l as Node3D).global_basis.z   # towards the light
	return Vector3(0.3, 0.6, 0.7).normalized()

func _look(dir: Vector3) -> void:
	var cam = Game.cam
	if cam == null: return
	dir = dir.normalized()
	if "yaw" in cam: cam.yaw = atan2(dir.x, dir.z)
	if "pitch" in cam: cam.pitch = clampf(asin(clampf(dir.y, -1, 1)), -1.2, 1.2)

func _frame() -> void:
	for i in 3: await RenderingServer.frame_post_draw

func _crop(_c: Vector2, _sc: float) -> Image:
	var img := get_viewport().get_texture().get_image()
	var c := Vector2(img.get_size()) * 0.5      # (the reticle is on the frame's centre)
	var sc := float(img.get_height()) / get_viewport().get_visible_rect().size.y
	var s := int(CROP * sc)
	var r := Rect2i(Vector2i(c) - Vector2i(s, s) / 2, Vector2i(s, s)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var o := img.get_region(r)
	# (kept at the frame's own pixels: the scorer works at the size the player sees)
	return o

const WEAPONS := ["arc_lancer", "scatter_bloom", "thump_lobber", "seeker_hive"]
const STATES := ["idle", "hit", "kill", "glance", "close"]

## Plates: the reticle alone, in each state and for each weapon, over flat black and then flat white (every other HUD
## panel hidden). From the pair the scorer gets the reticle's exact colour and coverage per pixel, and lays it over
## each sample's scene: no drift between frames, and the same scenes serve the before and the after.
func _plates() -> void:
	var cross: Control = hud.cross
	var hidden := []
	var holder := cross.get_parent()
	if holder is CanvasGroup: holder = holder.get_parent()   # (the reticle334 halo wraps the crosshair)
	for c in holder.get_children():
		if c != cross and c != cross.get_parent() and c is CanvasItem and (c as CanvasItem).visible: (c as CanvasItem).visible = false; hidden.append(c)
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if cl != hud and (cl as CanvasLayer).visible: (cl as CanvasLayer).visible = false; hidden.append(cl)
	var lay := CanvasLayer.new(); lay.layer = hud.layer - 1
	var rect := ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT); rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lay.add_child(rect); add_child(lay)
	var keep_w: String = Game.combat.current
	var keep_a := cross.modulate.a
	var keep_heat: float = hud.heat_shown
	hud.heat_shown = 0.0; hud.swap_t = 0.0
	for w in WEAPONS:
		Game.combat.current = w
		for stn in STATES:
			if stn == "close" and w != "arc_lancer": continue
			_state(stn)
			for col in [Color.BLACK, Color.WHITE]:
				rect.color = col; cross.queue_redraw()
				await _frame()
				_crop(Vector2.ZERO, 1.0).save_png("%s_plate_%s_%s_%s.png" % [prefix, w, stn, "k" if col == Color.BLACK else "w"])
	_state("idle"); cross.modulate.a = keep_a; hud.heat_shown = keep_heat
	Game.combat.current = keep_w
	lay.queue_free()
	for c in hidden: if is_instance_valid(c): c.visible = true
	print("[r334] plates %s" % prefix.get_file())

func _state(stn: String) -> void:
	var cross: Control = hud.cross
	hud.hit_t = 0.18 if stn in ["hit", "kill", "glance"] else 0.0
	hud.hit_kill = stn == "kill"
	hud.kill_t = 0.6 if stn == "kill" else 0.0
	_glance(stn == "glance")
	# near a wall: the level hud.gd's fade line settles on (the HUD doesn't tick while the logger holds the pause)
	cross.modulate.a = load("res://scripts/level/reticle334/reticle334.gd").wall_a() if stn == "close" else 1.0

func _sample() -> void:
	busy = true
	var i := taken
	if i == 0: _look(Vector3(0.2, 0.75, -0.6))
	elif i == 1: _look(_sun_dir())
	if i <= 1: for k in 4: await get_tree().process_frame
	get_tree().paused = true
	await _frame()
	if i == 0:
		await _plates()
		if OS.get_cmdline_user_args().has("--reticle334-plates-only"):
			print("[r334] done ", prefix); get_tree().quit(); return
	var cross: Control = hud.cross
	var cen: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var cam := get_viewport().get_camera_3d()
	var aim := "sky"
	if cam:
		var o := cam.project_ray_origin(cen); var d := cam.project_ray_normal(cen)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 400.0); q.collision_mask = 1 | 2 | 4
		if Game.player: q.exclude = [Game.player.get_rid()]
		var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			var col = h.collider
			var kind := "bot" if col and ((col as Node).is_in_group("bots") or (col as Node).is_in_group("boss")) else "scenery"
			aim = "%s %.0fm" % [kind, o.distance_to(h.position)]
	var subs_up: bool = float(hud.sub_a) > 0.05
	var prompt_up: bool = float(hud.prompt_a) > 0.05
	var tag := "%s_%02d" % [prefix, i]
	var a0 := cross.modulate.a
	cross.queue_redraw()
	await _frame(); _crop(cen, 1.0).save_png(tag + "_idle.png")
	get_viewport().get_texture().get_image().save_png(tag + "_full.png")
	cross.visible = false
	await _frame(); _crop(cen, 1.0).save_png(tag + "_bg.png")
	hud.visible = false
	await _frame(); _crop(cen, 1.0).save_png(tag + "_bare.png")
	hud.visible = true
	await _frame(); _crop(cen, 1.0).save_png(tag + "_bg2.png")   # (bg again: what moves on its own while paused)
	cross.visible = true
	print("[r334] sample %s zone %s weapon %s aim %s alpha %.2f subs %s prompt %s pitch %.2f cam %s" % [tag.get_file(),
		Game.story.current_id() if Game.story else "-", Game.combat.current if Game.combat else "-", aim, a0,
		subs_up, prompt_up, float(Game.cam.pitch) if Game.cam and "pitch" in Game.cam else 0.0,
		str(cam.global_position.snapped(Vector3.ONE * 0.1)) if cam else "-"])
	get_tree().paused = false
	taken += 1
	busy = false
	if taken >= n:
		print("[r334] done ", prefix)
		if OS.get_cmdline_user_args().has("--reticle334-quit"): get_tree().quit()

## the armour-glance state: reticle334 marks it on the HUD (hit_glance) when the fix is on; before, a glance drew
## exactly the hit marker (combat emits hit_marker(false) for a shot the plating stopped)
func _glance(on: bool) -> void:
	load("res://scripts/level/reticle334/reticle334.gd").set_glance(on)
