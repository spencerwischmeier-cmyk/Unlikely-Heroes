extends Node
## amb196 dev walk (`--amb196-walk[=out.tsv]`, with --no-title --no-cutscenes --no-bots --no-capture): glides Vesk (physics off) through
## the story zones in order at walking speed and, every 0.25 s, estimates the ambience heard at the camera: every playing looped
## player on the Amb / World / SFX buses (hero loops left out), its volume_db, its bus chain, its 3D distance roll-off
## (inverse distance x the linear max_distance fade) and the file's own RMS. Prints the total, the loudest three, and flags
## big jumps (> 6 dB in 1 s) and quiet stretches. Dev only.
const RMS := { "a35_crane_strain": -19.6, "a35_crew_beep_a_1": -21.2, "a35_haul_load": -21.1, "a35_haul_trundle": -20.5, "a35_jib_jam": -18.4, "a35_outbound": -25.8, "a35_scramble": -21.1, "air_rush": -19.0, "airship_engine": -15.6, "amb_docks": -23.5, "amb_gardens": -27.1, "amb_junkyard": -24.0, "amb_mast": -17.3, "amb_plaza": -23.7, "amb_route_freight": -18.9, "amb_route_wind": -19.2, "amb_terrace": -23.4, "amb_yard": -20.9, "area_whoosh": -28.0, "boss_defeat": -15.0, "boss_phase_roar": -12.6, "bot_chat_1": -16.2, "bot_chat_6": -21.9, "bot_chat_7": -22.1, "bot_chat_8": -27.8, "bot_die_1": -15.0, "bot_die_2": -22.7, "bot_die_3": -13.1, "cableway_hum": -18.1, "chars_bot_break": -19.0, "chars_crane_hurt": -20.3, "chars_crane_roar": -5.1, "chars_crew_grumble": -13.8, "chars_grudd_steam": -5.1, "checkpoint": -26.1, "chief_beacon_alarm": -15.3, "chief_defeat_deflate": -15.1, "chief_skid_charge": -15.6, "city_loop": -20.2, "crane_alarm_whoop": -13.1, "crane_jam_sputter": -16.1, "crane_move": -20.1, "crane_rearup_groan": -18.2, "crane_rip": -18.8, "crane_slam": -17.3, "crane_stun": -21.0, "crew_hammer": -25.4, "crowd_walla_cheer": -21.2, "crowd_walla_panic": -21.6, "cutscenes_boss_sting": -21.1, "cutscenes_card_freeze": -12.4, "cutscenes_card_plate": -17.9, "cutscenes_card_release": -12.6, "cutscenes_drop_whoosh": -14.4, "cutscenes_factory_whistle": -19.1, "cutscenes_holo_off": -23.3, "cutscenes_holo_on": -28.3, "cutscenes_next_jingle": -21.3, "cutscenes_radio_crackle": -19.1, "debris": -24.1, "docks_birds": -38.9, "docks_button": -25.7, "docks_conveyor_loop": -18.2, "docks_crane_motor": -18.1, "docks_crane_whir": -17.9, "docks_door_roll": -20.6, "docks_fish_market": -20.4, "docks_forklift_beep": -12.3, "docks_harbor_amb": -27.6, "docks_rope_creak": -21.6, "docks_ship_horn": -13.7, "docks_skybirds": -21.6, "dodger_ping": -17.2, "drone_hum": -21.1, "enemy_windup_slam": -16.1, "explode_big": -10.5, "explode_small": -14.2, "explode_sub": -10.4, "fight_clear": -16.8, "fountain": -23.7, "fw_burst_2": -24.6, "fw_burst_3": -25.8, "fw_launch_1": -31.0, "fw_launch_2": -28.8, "gardens_ambience": -28.7, "gardens_birds": -25.2, "gardens_bot": -15.7, "gardens_drone": -17.2, "gardens_waterfall": -18.5, "gizmart_chime": -16.4, "glide": -19.6, "glide_wind": -15.7, "grind_loop": -24.0, "hornet_buzz": -28.1, "hr_hornet_drop_1": -20.2, "hr_hornet_drop_2": -20.4, "hr_ledge_fall_1": -17.7, "hr_ledge_fall_2": -19.2, "hz_cargo_winch": -23.3, "hz_cover_break": -16.9, "hz_sprinkler_spray": -27.2, "hz_vent_hiss": -23.7, "hz_volt_blast": -15.8, "jet_loop": -23.4, "job_courier_loop": -22.9, "job_fail": -19.4, "job_finish": -19.9, "job_gold": -20.0, "junkyard_chimes": -26.2, "junkyard_clank": -16.5, "junkyard_creak": -22.4, "junkyard_radio": -14.8, "lance_vent": -17.2, "lift_move": -17.5, "lobber_explode": -17.4, "lowhp_beat": -12.1, "lvup_build": -23.4, "lvup_v5": -15.6, "magnet_hum": -21.2, "mast_antenna_hum": -21.0, "mast_crank": -19.4, "mast_dish_hum": -14.5, "mast_dish_powerup": -13.2, "mast_flag_loop": -25.5, "mast_radio": -20.2, "mast_radio_chatter": -20.3, "mast_spark": -19.9, "mast_transformer_buzz": -14.2, "mast_wind_gust": -17.4, "mk_kettle": -21.7, "mk_lantern_jingle": -22.2, "mk_market_bed": -29.0, "mk_wind_canvas": -26.0, "os_antenna": -24.7, "os_bees": -21.2, "os_bell": -26.4, "os_bird1": -25.1, "os_bird2": -24.1, "os_cart": -24.9, "os_chime": -24.0, "os_clank": -17.3, "os_creak": -24.1, "os_flagsnap": -21.7, "os_flock": -27.0, "os_gust": -22.0, "os_hammer": -23.1, "os_hiss": -26.8, "os_horn": -22.8, "os_kettle": -24.6, "os_leaves": -25.9, "os_pigeons": -24.4, "os_scrap_fall": -20.7, "os_tram": -24.7, "os_winch": -24.3, "overheat": -15.4, "page_pickup": -21.0, "panic_crowd_loop": -17.8, "panic_crowd_near_loop": -42.7, "panic_far_crash": -23.8, "panic_pa_chime": -18.4, "panic_ship_idle_loop": -13.6, "panic_ship_takeoff": -5.4, "panic_shuttle_horn": -7.6, "panic_siren_bell": -10.8, "panic_siren_klaxon": -11.8, "panic_siren_rise": -21.6, "panic_siren_wail": -17.3, "panic_siren_whoop": -10.8, "panic_skycar_honk_1": -9.1, "panic_skycar_honk_2": -7.8, "panic_skycar_zoom_1": -13.7, "panic_skycar_zoom_2": -12.3, "patch_hum": -25.6, "patch_panic": -21.8, "plaza_chime": -23.1, "plaza_crowd": -18.2, "plaza_fountain": -21.1, "plaza_pa": -19.4, "quake_crash": -19.2, "quake_rumble": -15.9, "rail_spark": -23.4, "rail_unlock": -12.3, "relay_destroy": -12.2, "relay_hum": -16.4, "roller_roll": -24.4, "rope_swing": -18.8, "s114_cheer_far": -24.2, "s114_pigeon_coo": -24.6, "s50_air_traffic": -28.0, "s50_bucket_clang": -24.1, "s50_cable_wind": -26.6, "s50_can_tumble_2": -26.6, "s50_hull_creak_1": -24.6, "s50_hull_creak_2": -25.3, "s50_water_lap": -26.2, "s83_blimp_drone": -25.4, "s83_confetti_pop": -26.5, "s83_forklift_putt": -25.6, "s83_fruit_net": -25.4, "s83_gen_start": -21.9, "s83_kite_flap": -13.0, "s83_skycar_pass": -28.0, "s83_tug_horn": -24.7, "s83_valve_burst": -23.3, "secret_found": -18.0, "ship_horn": -5.7, "ship_idle_loop": -8.3, "ship_land": -9.2, "ship_sputter": -17.7, "ship_takeoff": -6.3, "slide_gravel": -21.3, "slide_metal": -18.8, "slide_stone": -20.1, "slide_wood": -20.9, "sparkle_loop": -31.7, "terrace_chimes": -37.3, "terrace_fan": -9.9, "terrace_kettle": -6.8, "terrace_market": -28.1, "terrace_updraft": -15.4, "turbine_loop": -14.7, "vending_hum": -32.9, "victory_sting": -20.5, "weapon_levelup": -19.0, "weapon_v5": -17.8, "weld_bead_run": -26.5, "weld_seam_cool": -29.5, "welder_die": -20.4, "welder_torch_flare": -18.0, "welder_vent_steam": -16.1, "wind_loop": -21.7, "yard_cheer": -11.5, "yard_conveyor": -15.7, "yard_crate_land": -16.7, "yard_pa_chime": -24.4, "yard_siren": -4.1, "yard_smelter": -8.9, "yard_weld": -23.5, "zone_alarm": -22.3 }
const HERO := ["jet_loop", "grind_loop", "glide_wind", "thrust", "air_rush", "rail"]
const SPEED := 7.0
var out := ""
var by_len := {}
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--amb196-walk="): out = a.substr(14)
	_go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 240:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if OS.get_cmdline_user_args().has("--amb196-where"):
		_where(); get_tree().quit(0); return
	for n in RMS:
		if Snd.streams.has(n):
			var s: AudioStream = Snd.stream(n)
			if s: by_len[snappedf(s.get_length(), 0.001)] = n
	var L = Game.level
	var pts: Array = []
	for z in L.zones:
		var c: Vector2 = z.rect.get_center()
		pts.append([z.id, Vector3(c.x, float(z.get("y", 0.0)) + 1.2, c.y)])
	var pl: Node3D = Game.player
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	pl.global_position = pts[0][1]
	for i in 120:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var t := 0.0
	var hist: Array = []
	var quiet_t := 0.0
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1][1]; var b: Vector3 = pts[i][1]
		var n := maxi(1, int(a.distance_to(b) / SPEED / 0.25))
		print("[amb196] ---- %s -> %s (%.0f m)" % [pts[i - 1][0], pts[i][0], a.distance_to(b)])
		for k in n + 8:
			var f := minf(float(k) / n, 1.0)
			pl.global_position = a.lerp(b, f)
			for j in 15:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			t += 0.25
			var s := _sample()
			hist.append(s.total)
			var jump := 0.0
			if hist.size() > 4: jump = s.total - hist[hist.size() - 5]
			var d = Snd.director
			var area: String = d.area if d else ""
			var isl: String = d.cur_island if d else ""
			var flag := ""
			if absf(jump) > 6.0: flag += " JUMP%+.1f" % jump
			if s.total < -42.0: quiet_t += 0.25
			else: quiet_t = 0.0
			if quiet_t >= 1.0: flag += " QUIET"
			var line := "%.2f\t%s\t%s\t%s\t%.1f\t%s\t%s\t%s" % [t, pts[i][0], area, isl if isl != "" else "(air)", s.total, str(pl.global_position.snapped(Vector3(1, 1, 1))), s.top, flag]
			rows.append(line)
			if flag != "" or int(t * 4) % 8 == 0: print("[amb196] ", line)
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string("t\tzone\tarea\tisland\ttotal_db\tpos\ttop\tflag\n" + "\n".join(rows) + "\n")
	print("[amb196] walk done, %d samples" % rows.size())
	get_tree().quit(0)

var known := {}
var seen := {}
func _known() -> void:
	known.clear()
	var d = Snd.director
	if d: for a in d.beds: known[d.beds[a]] = "amb_" + a
	var sp: Node = Game.main.get_node_or_null("AudioSpace") if Game.main else null
	if sp == null:
		for c in get_tree().root.find_children("*", "Node", true, false):
			if c.get_script() and str(c.get_script().resource_path).ends_with("audio_space.gd"): sp = c; break
	if sp: for b in sp.beds: known[sp.beds[b]] = b
	for n in Snd.loops: known[Snd.loops[n]] = n
	var rev := {}
	for c in Snd._loop_streams: rev[Snd._loop_streams[c]] = c
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if p.stream and rev.has(p.stream): known[p] = rev[p.stream]

func _name(p: Node, s: AudioStream) -> String:
	if known.has(p): return known[p]
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	if p.has_meta("n"): return str(p.get_meta("n"))
	return "?%s/%s(%.1fs)" % [p.get_parent().name, p.name, s.get_length()]

func _bus_db(bus: StringName) -> float:
	var db := 0.0
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i >= 0 and guard < 8:
		db += AudioServer.get_bus_volume_db(i)
		if i == 0: break
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return db

func _sample() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = Game.player.global_position + Vector3(0, 2.5, 0)   # the camera rig sleeps with the (frozen) player: hear from just above him
	if Engine.get_process_frames() % 60 < 16 or known.is_empty(): _known()
	var pow_sum := 0.0
	var parts: Array = []
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if not p.playing or p.stream == null: continue
		var bus: StringName = p.bus
		if bus != &"Amb" and bus != &"World" and bus != &"SFX": continue
		var s: AudioStream = p.stream
		var looped: bool = s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)
		if not looped: continue
		var nm := _name(p, s)
		var skip := false
		for h in HERO: if nm.contains(h): skip = true
		if skip: continue
		var db: float = p.volume_db + _bus_db(bus) + float(RMS.get(nm, -22.0))
		if p is AudioStreamPlayer3D:
			var d: float = maxf(ear.distance_to(p.global_position), 0.1)
			var g := (p as AudioStreamPlayer3D).unit_size / d
			var md: float = p.max_distance
			if md > 0.0: g *= maxf(0.0, 1.0 - d / md)
			if g <= 0.0: continue
			db += minf(linear_to_db(g), 0.0) if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED else 0.0
		if nm.begins_with("?") and not seen.has(p):
			seen[p] = true
			print("[amb196] unknown loop %s bus=%s vol=%.1f 3d=%s pos=%s unit=%s maxd=%s att=%s path=%s" % [nm, bus, p.volume_db, p is AudioStreamPlayer3D, p.global_position if p is Node3D else "-", p.get("unit_size"), p.get("max_distance"), p.get("attenuation_model"), p.get_path()])
		if db < -70.0: continue
		pow_sum += pow(10.0, db / 10.0)
		parts.append([db, nm])
	parts.sort_custom(func(x, y): return x[0] > y[0])
	var top := ""
	for k in mini(4, parts.size()): top += "%s:%.0f " % [parts[k][1], parts[k][0]]
	return { total = 10.0 * log(maxf(pow_sum, 1e-12)) / log(10.0), top = top }

## `--amb196-where`: where the props are vs where the sounds that belong to them are
func _where() -> void:
	for n in Game.level.find_children("*", "Node3D", true, false):
		var nm := String(n.name).to_lower()
		for k in ["ms_transformer", "ms_kiosk", "ms_office", "dk_fish_stall", "rt_cable_tower", "antenna", "yagi", "dipole", "cabinet", "mooring", "bollard"]:
			if nm.contains(k): print("[amb196-where] prop %s at %s" % [n.get_path(), (n as Node3D).global_position.snapped(Vector3(0.1, 0.1, 0.1))]); break
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if p.bus == &"Master" and p.stream: print("[amb196-where] MASTER-BUS %s loop=%s playing=%s len=%.1f" % [p.get_path(), p.stream.get("loop"), p.playing, p.stream.get_length()])
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if p.stream and p.stream.get("loop") == true:
			print("[amb196-where] loop %s at %s maxd %.0f" % [p.get_path(), p.global_position.snapped(Vector3(0.1, 0.1, 0.1)), p.max_distance])
