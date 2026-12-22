extends Node
## set260 probe (`--set260-probe`, headless; add `--set260-force-pc` so the PC graphics / display path runs with no
## window). Mid-game, through the settings menu's own _set_opt (what a click does), every option is set to each of
## its values (sliders: low and high) and then back. After each change: does the live state it drives move (applies
## live), after the way back is everything exactly as before (viewport, environment, sun, camera, buses, HUD, pad,
## frame cap, Game flags), how long the apply took, and a save -> reload round trip of all values.
## The graphics rows change with the tree paused, as they do under the real settings menu, and the level runs on between rows:
## the passes that switch shadows and fades by distance work all the time, and what they did used to count as "not restored" (t716).
## Exits 1 if anything is not restored, has no live effect or is lost by the reload. `--set260-break` spoils two way-backs on
## purpose (SHADOWS leaves one piece's shadow switched, BLOOM leaves the fog flipped): both must be reported.
## `--set260-at=<s>` waits that long first (default 25); `--set260-when=voice` waits for a voice line to be playing.
const PCS := preload("res://scripts/pc_settings.gd")
const Pad := preload("res://scripts/pad.gd")
var M: Node
var L
var ctx := "calm"

## option -> values to try (others: every choice)
const SLIDERS := { look = [40.0, 200.0], master = [0.0, 50.0], music = [0.0, 40.0], sfx = [0.0, 50.0], voice = [0.0, 50.0],
	brightness = [50.0, 150.0], fov = [45.0, 80.0], pad_look = [50.0, 200.0], pad_deadzone = [5.0, 45.0] }
const TOGGLES := ["invert_y", "subtitles", "show_fps", "invert_x", "recenter", "bg_audio", "vibration"]
## what each option should move (snapshot keys)
const DRIVES := {
	gfx_preset = ["vp_taa", "vp_msaa", "vp_scale", "env_sdfgi", "env_ssao", "sun_dist", "vp_lod"], shadows = ["sun_dist", "sun_mode", "vp_patlas"],
	aa = ["vp_taa", "vp_msaa", "vp_ssaa"], render_scale = ["vp_scale"], upscaler = ["vp_smode"], gi = ["env_sdfgi"], ao = ["env_ssao", "env_ssil"],
	vfog = ["env_vfog"], ssr = ["ssr_allowed"], bloom = ["env_glow"], aniso = ["vp_aniso"], lod = ["vp_lod"],
	window_mode = [], window_size = [], vsync = [], fps_cap = ["max_fps"], brightness = ["env_bright"], show_fps = ["fps_label"],
	look = ["cam_msens"], invert_y = ["cam_invy"], aim_assist = ["cam_assist"], master = ["bus_Master"], music = ["bus_Music"], sfx = ["bus_SFX"],
	voice = ["bus_Voice"], subtitles = ["hud_subs"], sub_size = ["hud_large", "cut_font"], sub_bg = ["hud_solid"], shake = ["shake"],
	hitstop = ["hitstop"], flashing = ["flash"], difficulty = ["difficulty"], fov = ["cam_fov", "cam_camfov"], cam_dist = ["cam_boom"],
	invert_x = ["cam_invx"], recenter = ["cam_recenter"], pad_look = ["cam_psens"], pad_icons = ["pad_style"], vibration = ["pad_vib"],
	pad_deadzone = ["dz_move", "dz_look"], bg_audio = [],
	hold_fire = ["hold"], hold_aim = ["hold"], hold_wheel = ["hold"], hold_jump = ["hold"],
}

func _ready() -> void:
	L = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _snap() -> Dictionary:
	var vp := get_viewport()
	var d := {}
	d.vp_taa = vp.use_taa; d.vp_msaa = vp.msaa_3d; d.vp_ssaa = vp.screen_space_aa; d.vp_scale = vp.scaling_3d_scale; d.vp_smode = vp.scaling_3d_mode
	d.vp_aniso = vp.anisotropic_filtering_level; d.vp_lod = vp.mesh_lod_threshold; d.vp_patlas = vp.positional_shadow_atlas_size; d.vp_mip = vp.texture_mipmap_bias
	var m = Game.main
	var env: Environment = m.get("env") if m else null
	if env:
		d.env_sdfgi = env.sdfgi_enabled; d.env_ssao = env.ssao_enabled; d.env_ssil = env.ssil_enabled; d.env_vfog = env.volumetric_fog_enabled
		d.env_glow = env.glow_enabled; d.env_ssr = env.ssr_enabled; d.env_bright = snappedf(env.adjustment_brightness, 0.001); d.env_adj = env.adjustment_enabled
	var sun: DirectionalLight3D = m.get("sun") if m else null
	if sun: d.sun_dist = sun.directional_shadow_max_distance; d.sun_mode = sun.directional_shadow_mode; d.sun_blend = sun.directional_shadow_blend_splits
	d.ssr_allowed = PCS.ssr_allowed; d.max_fps = Engine.max_fps
	var c = Game.cam
	if c:
		d.cam_msens = snappedf(c.mouse_sens, 0.00001); d.cam_psens = snappedf(c.pad_sens, 0.001); d.cam_invy = c.invert_y; d.cam_invx = c.invert_x
		d.cam_assist = [c.aim_assist, c.assist_strength]; d.cam_fov = c.base_fov; d.cam_boom = c.user_boom; d.cam_recenter = c.recenter
		d.cam_camfov = 0.0
	for b in ["Master", "Music", "SFX", "Voice", "World", "Amb"]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0: d["bus_" + b] = [snappedf(AudioServer.get_bus_volume_db(i), 0.01), AudioServer.is_bus_mute(i)]
	var h = Game.hud
	if h: d.hud_subs = h.subtitles; d.hud_large = h.sub_large; d.hud_solid = h.sub_solid
	var cs = M.get("cutscenes")
	if cs and "sub_rt" in cs and cs.sub_rt: d.cut_font = cs.sub_rt.get_theme_font_size("normal_font_size")
	d.shake = Game.shake_scale; d.hitstop = Game.hitstop_reduced; d.flash = Game.reduce_flash; d.difficulty = Game.difficulty
	d.pad_style = Pad.style; d.pad_vib = Pad.vibration
	d.dz_move = snappedf(InputMap.action_get_deadzone("move_forward"), 0.001) if InputMap.has_action("move_forward") else 0.0
	d.dz_look = snappedf(InputMap.action_get_deadzone("look_left"), 0.001) if InputMap.has_action("look_left") else 0.0
	d.hold = str((load("res://scripts/level/a11y495/a11y495_hold.gd") as Script).get("mode"))
	d.fps_label = M.fps_label.visible if M.fps_label else false
	return d

## shadow253 / vfx255 state over the whole level (graphics rows only: a full tree walk)
func _deep() -> Dictionary:
	var d := { cast_on = 0, cast_off = 0, cast_only = 0, prox = 0, nearfade = 0, sorted = 0, aabb = 0.0, fade_self = 0 }
	var seen := {}
	var casts := {}; var fades := {}
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		casts[gi.get_instance_id()] = gi.cast_shadow
		match gi.cast_shadow:
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON: d.cast_on += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: d.cast_off += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: d.cast_only += 1
		if gi.visibility_range_end_margin > 0.0 and gi.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF: d.fade_self += 1; fades[gi.get_instance_id()] = true
		if g is GPUParticles3D:
			var p := g as GPUParticles3D
			if p.draw_order == GPUParticles3D.DRAW_ORDER_VIEW_DEPTH: d.sorted += 1
			d.aabb += p.visibility_aabb.size.length()
			var m := p.draw_pass_1.surface_get_material(0) if p.draw_pass_1 and p.draw_pass_1.get_surface_count() > 0 else null
			if p.material_override: m = p.material_override
			if m is BaseMaterial3D and not seen.has(m):
				seen[m] = true
				if (m as BaseMaterial3D).proximity_fade_enabled: d.prox += 1
				if (m as BaseMaterial3D).distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: d.nearfade += 1
	d.aabb = snappedf(d.aabb, 0.1)
	d.casts = casts; d.fades = fades
	return d

## pieces present in both walks whose cast flag differs (pieces made or freed meanwhile by the game don't count)
func _cast_changed(a: Dictionary, b: Dictionary) -> int:
	var n := 0
	for id in a.casts:
		if b.casts.has(id) and b.casts[id] != a.casts[id]:
			n += 1
			var o := instance_from_id(id) as Node
			if o: print("[set260]     cast flag %d->%d on %s" % [a.casts[id], b.casts[id], o.get_path()])
	return n

## the same for the fade at the draw distance (the batcher still joins pieces half a minute in: the joined ones are freed)
func _fade_changed(a: Dictionary, b: Dictionary) -> int:
	var n := 0
	for id in a.casts:
		if not b.casts.has(id) or a.fades.has(id) == b.fades.has(id): continue
		n += 1
		var o := instance_from_id(id) as Node
		if o: print("[set260]     fade %s on %s" % ["lost" if a.fades.has(id) else "gained", o.get_path()])
	return n

func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k in a:
		if k == "cam_camfov": continue
		if str(a[k]) != str(b.get(k)): out.append("%s %s->%s" % [k, a[k], b.get(k)])
	return out

## `--set260-break`: one thing left as the option's other value would leave it
func _spoil(k: String) -> void:
	if k == "bloom": Game.main.env.volumetric_fog_enabled = not Game.main.env.volumetric_fog_enabled; return
	for g in L.find_children("*", "MeshInstance3D", true, false):
		if (g as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			(g as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return

func _vals(k: String) -> Array:
	if SLIDERS.has(k): return SLIDERS[k]
	if k in TOGGLES: return [not bool(M.settings[k])]
	if k == "window_size": return PCS.sizes().slice(0, 2)
	var o: Array = M._opts(k)
	var out := []
	for i in o.size(): if i != int(M.settings[k]): out.append(i)
	return out

## `--set260-launch` (i679): the game was started with settings already saved. Did anything built during the launch put its own
## value over one of them? Then 40 s of play: does anything drift while nobody touches the menu?
func _launch() -> void:
	var was := _snap()
	M._apply_settings()
	await _frames(3)
	var over := _diff(_snap(), was)
	over = over.filter(func(x: String) -> bool: return not x.begins_with("env_ssr "))      # area_mood's own switch, held off by ssr_allowed
	print("[set260] started with preset %s: %s" % [M._opts("gfx_preset")[int(M.settings.gfx_preset)], "every saved setting held" if over.is_empty() else "OVERWRITTEN (saved -> found) " + ", ".join(over)])
	var base := _snap(); var drift := {}
	for i in 80:
		await get_tree().create_timer(0.5, true, false, true).timeout
		if not PCS.ssr_allowed and base.has("env_ssr") and _snap().env_ssr: drift["env_ssr on though REFLECTIONS is OFF"] = 1
		for x: String in _diff(base, _snap()): if not x.begins_with("env_ssr "): drift[x] = 1
	print("[set260] 40 s of play: ", "nothing drifted" if drift.is_empty() else "DRIFT " + ", ".join(drift.keys()))
	print("[set260] launch ", "PASS" if over.is_empty() and drift.is_empty() else "FAIL")
	get_tree().quit(0 if over.is_empty() and drift.is_empty() else 1)

func _run() -> void:
	while Game.main == null or Game.cam == null or Game.player == null: await get_tree().process_frame
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("systems/menus.gd"): M = n; break
	var wait := 25.0
	var when := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set260-at="): wait = a.substr(12).to_float()
		if a.begins_with("--set260-when="): when = a.substr(14)
		if a.begins_with("--set260-ctx="): ctx = a.substr(13)
	await get_tree().create_timer(wait, true, false, true).timeout
	if when == "voice":
		var t0 := Time.get_ticks_msec()
		while not (Snd.voice_player and Snd.voice_player.playing) and Time.get_ticks_msec() - t0 < 240000: await get_tree().process_frame
		print("[set260] voice line playing: ", Snd.voice_player.playing)
	if when == "boss":
		var t0 := Time.get_ticks_msec()
		while Game.get("boss") == null and get_tree().get_nodes_in_group("boss").is_empty() and Time.get_ticks_msec() - t0 < 400000: await get_tree().process_frame
		print("[set260] boss present: ", not get_tree().get_nodes_in_group("boss").is_empty())
	var cm := get_viewport().get_camera_3d()
	print("[set260] ctx=%s start (pc path %s)  launch state: vsync=%d (menu %s) max_fps=%d (menu %s) lod=%.2f msaa=%d taa=%s patlas=%d mip=%.2f" % [ctx, PCS.pc(),
		DisplayServer.window_get_vsync_mode(), M._opts("vsync")[int(M.settings.vsync)], Engine.max_fps, M._opts("fps_cap")[int(M.settings.fps_cap)],
		get_viewport().mesh_lod_threshold, get_viewport().msaa_3d, get_viewport().use_taa, get_viewport().positional_shadow_atlas_size, get_viewport().texture_mipmap_bias])
	if OS.get_cmdline_user_args().has("--set260-launch"): await _launch(); return
	var s0 := _snap()
	var keys: Array = M.settings.keys()
	var bad := 0; var dead := 0; var worst := 0.0
	var spoil := OS.get_cmdline_user_args().has("--set260-break")
	for k in keys:
		if not DRIVES.has(k): print("[set260] %s: not in the probe's table" % k); continue
		var gfx: bool = k == "gfx_preset" or PCS.PRESET_ROWS.has(k)
		var held: bool = gfx and not get_tree().paused
		if held: get_tree().paused = true; await _frames(2)
		var deep0 := _deep() if gfx else {}
		var orig = M.settings[k]
		var moved := []
		var tmax := 0.0
		for v in _vals(k):
			var t0 := Time.get_ticks_usec()
			M._set_opt(k, v)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			tmax = maxf(tmax, ms)
			await _frames(3)
			var s1 := _snap()
			for f in DRIVES[k]:
				if str(s1.get(f)) != str(s0.get(f)) and not moved.has(f): moved.append(f)
			if k == "fps_cap" or k == "vsync":
				print("[set260]   %s=%s (%s): max_fps %d" % [k, v, M._opts(k)[int(v)], Engine.max_fps])
		M._set_opt(k, orig)
		if spoil and k in ["shadows", "bloom"]: _spoil(k)
		await _frames(3)
		var deep1 := _deep() if gfx else {}
		if held and not get_tree().paused: print("[set260] %s: the game unpaused itself, its deep check may count the level's own work" % k)
		if held: get_tree().paused = false; await _frames(10)      # area_mood.gd puts its reflections back when it runs again
		var s2 := _snap()
		var left := _diff(s0, s2)
		if gfx:
			for dk in ["prox", "nearfade", "sorted"]:
				if deep0[dk] != deep1[dk]: left.append("deep %s %s->%s" % [dk, deep0[dk], deep1[dk]])
			var fc := _fade_changed(deep0, deep1)
			if fc > 0: left.append("deep fades changed on %d pieces" % fc)
			var cc := _cast_changed(deep0, deep1)
			if cc > 0: left.append("deep cast flags changed on %d pieces" % cc)
			if k == "gfx_preset": print("[set260]   shadow253/vfx255 state: cast on/off/only %d/%d/%d, soft-fade mats %d, near-fade mats %d, depth-sorted %d, fade-self %d, sun blend_splits %s" % [deep1.cast_on, deep1.cast_off, deep1.cast_only, deep1.prox, deep1.nearfade, deep1.sorted, deep1.fade_self, s2.get("sun_blend")])
		worst = maxf(worst, tmax)
		var live := "n/a (no window)" if (DRIVES[k] as Array).is_empty() else ("LIVE" if moved.size() > 0 else "NO CHANGE")
		if live == "NO CHANGE": dead += 1
		if not left.is_empty(): bad += 1
		print("[set260] %-13s %-16s back=%s apply<=%.1f ms %s" % [k, live, "OK" if left.is_empty() else "WRONG", tmax, ("left: " + ", ".join(left)) if not left.is_empty() else ""])
		s0 = s2   # carry on from the state as it is
	# save -> reload
	var path: String = M.SETTINGS_PATH
	var keep := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	var want: Dictionary = M.settings.duplicate()
	var tries := { gfx_preset = 1, shadows = 1, fov = 66.0, vsync = 1, fps_cap = 1, sub_size = 1, flashing = 1, master = 70.0, pad_icons = 2, invert_x = true, cam_dist = 2, window_size = "1280x720" }
	for k in tries: if M.settings.has(k): M.settings[k] = tries[k]
	if M.settings.has("gfx_preset"): M.settings.gfx_preset = PCS.match_preset(M.settings)
	want = M.settings.duplicate()
	M._save_settings()
	for k in M.settings: M.settings[k] = M.settings_defaults[k]
	M._load_settings()
	var mism := []
	for k in want: if str(want[k]) != str(M.settings[k]): mism.append("%s %s->%s" % [k, want[k], M.settings[k]])
	print("[set260] save/reload: %s %s" % ["OK" if mism.is_empty() else "MISMATCH", ", ".join(mism)])
	if keep.size() > 0:
		var f := FileAccess.open(path, FileAccess.WRITE); f.store_buffer(keep); f.close()
	else: DirAccess.remove_absolute(path)
	print("[set260] ctx=%s TOTAL %d options, %d not restored, %d no live change, worst apply %.1f ms" % [ctx, keys.size(), bad, dead, worst])
	get_tree().quit(0 if bad == 0 and dead == 0 and mism.is_empty() else 1)
