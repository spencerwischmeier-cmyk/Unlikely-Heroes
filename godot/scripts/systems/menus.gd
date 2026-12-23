extends Node
## Menus: the title screen, the pause menu and settings. Keyboard, mouse and gamepad all work
## (arrows / WASD / D-pad / left stick to move, Enter / Space / A to pick, Esc / B to go back).
##
## Title screen ("UNLIKELY HEROES": Continue / New Game / Settings / Quit, plays Snd.music("title"))
##   shows on normal runs only. It holds the story's opening cutscene until a game is started:
##   New Game wipes the save and plays the intro, Continue loads the save and skips it.
## Pause menu (Esc / pad Start): Resume, Settings, Moves / bot file / side jobs, Restart from checkpoint, Quit to title.
## Settings (2026-12-07): a tabbed page (GRAPHICS, DISPLAY, AUDIO, CONTROLS with key rebinding, CAMERA, GAMEPLAY) with a
##   description panel for the focused option; what the graphics / display / camera / key rows do is in scripts/pc_settings.gd
##   (`--old-settings` brings back the single list below). Q / E or LB / RB switch tabs, RESET TAB, Alt+Enter toggles
##   borderless. Tests: --settings-test (now also presets, camera, a key swap), --pc-gfx-test (needs a window: every
##   graphics / display value onto the viewport), --settings-tab=<id> / --settings-focus=<key> for shots.
## Old settings list: look sensitivity, invert Y, master / music / sfx / voice volume, subtitles. Saved in
##   user://settings.cfg. Audio buses "Music", "SFX" and "Voice" are created at runtime if missing
##   and Snd's players are routed onto them.
## `--continue-test` (headless, --no-title --no-bots): stands Vesk on every checkpoint (is it saved?), puts him back on
##   each the way Continue does (does he land on a floor, which area does the pause card name?), knocks him out
##   (back on the checkpoint, hull full) and checks the no-checkpoint fallback; prints PASS/FAIL and quits.
##   It needs --no-bots: with bots up, a checkpoint's fight can knock Vesk off his spot or out mid-check and
##   the floor / area checks fail for reasons that have nothing to do with Continue.
## Debug: the title is skipped with --shot / --no-title / --at= / --story-auto / --cut=; --title
##   forces it, --pause-menu and --settings open those after a moment (for screenshots).
## Checkpoints: touching one saves its spot and heading (Continue puts Vesk back there; a save without one starts
##   at the checkpoint nearest the next story zone).
##
## UX pass (2026-12-04, `--no-ux-pass` turns it off):
##   - every control hint follows the device in hand (keys, pad or touch), on the title, pause, settings and moves
##   - the title says where Continue picks up ("Market Terrace · 1,240 sprockets · finds 5/15"), or that there is
##     no save yet; New Game over an existing save asks once more before it wipes it ("START OVER?")
##   - QUIT is left off in a browser (it can't close the tab)
##   - the pause card has a "where am I" line under the job: the area Vesk is in and its finds (the one-time
##     discoveries the polish scripts remember in the save, FIND_AREAS), with the total
##   - the bot file toast names the bot; side jobs not done yet read "TO DO"
##
## ux39 (2026-12-05, `--no-ux39` turns it off): Pause > LEVEL PROGRESS, the level's washers, finds, Gripe, Pink Slip
##   Page and Chrome Nibs (rows and drawing: systems/progress39.gd). Up / down (or a drag) scroll, Esc / B / BACK go
##   back. On touch screens the pause card and the settings, moves and progress pages scale up to fill the phone
##   (fit_scale), so their text stays readable at 844x390.

const A497 := preload("res://scripts/level/a11y497/a11y497.gd")
const F290 := preload("res://scripts/level/find290/find290.gd")
const P32 := preload("res://scripts/polish32.gd")
const SETTINGS_PATH := "user://settings.cfg"
const BUSES := ["Music", "SFX", "Voice"]
const HD := preload("res://scripts/ui/hud_draw.gd")
const O1072 := preload("res://scripts/level/o1072/o1072.gd")   # o1072: menus draw what changed (`--no-o1072`)
const Jobs := preload("res://scripts/systems/side_jobs.gd")
const Roster := preload("res://scripts/level/enemy_roster.gd")   # foes41: the bot file hides types this level leaves out
const T27 := preload("res://scripts/systems/teach27.gd")
const CYAN := Color(0.45, 0.95, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const U495 := preload("res://scripts/level/ui495/ui495.gd")   # ui495: PC spacing / alignment fixes (--no-ui495)
const PAUSE_SIZE := Vector2(1160, 640)
const Pc127 := preload("res://scripts/systems/pc127.gd")
const P39 := preload("res://scripts/systems/progress39.gd")
const PROGRESS_SIZE := Vector2(1180, 712)
const MOVES_SIZE := Vector2(1180, 690)
const SETTINGS_SIZE := Vector2(780, 650)
const P497 := preload("res://scripts/level/pad497/pad497.gd")
const PCS := preload("res://scripts/pc_settings.gd")   # tabbed PC settings (graphics, display, keys...)
const O237 := preload("res://scripts/level/open237/open237.gd")
const Teach := preload("res://scripts/systems/teach.gd")
const Pad := preload("res://scripts/pad.gd")   # pad48: controller layout, rebinding and glyphs
const SETTINGS_PC_SIZE := Vector2(1320, 790)

var settings := { look = 100.0, invert_y = false, aim_assist = 2, master = 100.0, music = 80.0, sfx = 100.0, voice = 100.0, subtitles = true,
	difficulty = 1, shake = 2, hitstop = 0, sub_size = 0, sub_bg = 0, flashing = 0, vsync = 0, fps_cap = 0 }
## Choice rows (a value cycles through these). Every default is the game as it was tuned.
const CHOICES := {
	difficulty = ["RELAXED", "NORMAL", "SPICY"],
	shake = ["OFF", "LOW", "FULL"],
	hitstop = ["ON", "REDUCED"],
	sub_size = ["NORMAL", "LARGE"],
	sub_bg = ["SOFT", "SOLID"],
	flashing = ["ON", "REDUCED"],
	aim_assist = ["OFF", "LOW", "FULL", "STRONG"],
	vsync = Pc127.VSYNC_NAMES,       # pc127 (desktop only): SMOOTH = tear-free without waiting for a late frame
	fps_cap = Pc127.FPS_NAMES,       # pc127 (desktop only): frame-rate cap, NONE = the screen / vsync decides
}
const CHOICE_DEFAULTS := { difficulty = 1, shake = 2, hitstop = 0, sub_size = 0, sub_bg = 0, flashing = 0, aim_assist = 2, vsync = 0, fps_cap = 0 }
const CHOICE_HINTS := {
	difficulty = ["Softer hits, bots that take turns, a bigger hull, and checkpoints that patch you up.", "The way it was built to be played.", "Harder hits, quicker shots, a smaller hull."],
}

var layer: CanvasLayer
var font: Font
var body: Font
var pause_art: Control
var all_buttons: Array = []
var ui_t := 0.0
var title_root: Control
var pause_root: Control
var settings_root: Control
var title_buttons: VBoxContainer
var pause_buttons: VBoxContainer
var continue_btn: Button
var settings_hint: Label
var settings_scroll: ScrollContainer
var setting_rows := {}      # key -> { slider/check, value label }
var state := ""             # "", "title", "pause", "settings"
var settings_from := ""
var title_cam: Camera3D
var cam_t := 0.0
var held_intro := false
var cutscenes: Node
var route_t := 0.0
var prev_mouse := Input.MOUSE_MODE_CAPTURED
var hud_was := true
var ux := not OS.get_cmdline_user_args().has("--no-ux-pass")
var ui_dev := 0             # the device in hand for hints: 0 keyboard / mouse, 1 pad, 2 touch
var title_hint: Label
var title_info: Label
var settings_keys: Label
var new_btn: Button
var new_armed := 0.0        # > 0: New Game was pressed once over a save (seconds left to press again)
var progress_btn: Button     # ux39
var progress_root: Control
var progress_card: Control
var progress_scroll: ScrollContainer
var progress_list: VBoxContainer
var progress_hint: Label
var progress_head: Control
var moves_card: Control
var settings_card: Control
# tabbed settings page (pc_settings.gd)
var tab_ids: Array = []        # tab ids shown, in order
var tab_pages := {}            # tab id -> VBoxContainer of its rows
var tab_btns := {}             # tab id -> Button
var tab_first := {}            # tab id -> first focusable row control
var tab_cur := ""
static var tab_last := ""      # the tab the page opens on (the last one used)
var row_tab := {}              # setting key -> tab id
var info_art: Control          # the right-hand description panel
var info_key := ""
var info_note := ""            # one-off line under the description ("R was on DODGER PING: swapped.")
var bind_btns := {}            # "row:slot" -> Button
var _gpu_name := ""
var listening := {}            # { row, slot, t } while waiting for a key to bind
var _no_f277 := OS.get_cmdline_user_args().has("--no-flake277")
var fps_label: Label
var fps_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	if P39.on: _pad_ui_actions()
	if PCS.on(): settings.merge(PCS.DEFAULTS)
	settings_defaults = settings.duplicate()
	_load_settings()
	_build_ui()
	_apply_settings.call_deferred()
	if PCS.on():
		(func(): PCS.apply_display(settings, true); PCS.apply_keys()).call_deferred()
		get_tree().create_timer(1.5, true).timeout.connect(PCS.apply_keys)   # actions some systems add a little later
	Game.checkpoint_reached.connect(_on_checkpoint)
	ui_dev = 2 if preload("res://scripts/device.gd").touch() else (1 if OS.get_cmdline_user_args().has("--pad-ui") else 0)   # --pad-ui: shots with pad hints
	var args := OS.get_cmdline_user_args()
	var test := false
	for a in args:
		if a.begins_with("--shot") or a == "--no-title" or a.begins_with("--at=") or a == "--story-auto" or a.begins_with("--cut") or a == "--no-bots" \
				or (a.begins_with("--qa-") and a != "--qa-nodes" and P32.on("tests")):   # (polish32: the qa checks need no --no-title)
			test = true
	if args.has("--title") or not test:
		_hold_intro()
		_show_title.call_deferred()
	if args.has("--auto-continue"): get_tree().create_timer(1.0, true).timeout.connect(func(): _start(true))
	if args.has("--auto-new"): get_tree().create_timer(1.0, true).timeout.connect(func(): _start(false))   # test: press New Game
	if args.has("--pause-menu"): get_tree().create_timer(1.2).timeout.connect(open_pause)
	for a in args:
		if a == "--moves-menu" or a.begins_with("--moves-menu="):
			get_tree().create_timer(a.substr(13).to_float() if a.contains("=") else 1.2).timeout.connect(_moves_test)
	if args.has("--settings"): get_tree().create_timer(1.2).timeout.connect(func(): open_pause(); _open_settings())
	if args.has("--settings-test"): get_tree().create_timer(1.2).timeout.connect(_settings_test)
	if args.has("--pc-gfx-test"): get_tree().create_timer(1.0).timeout.connect(_pc_gfx_test)
	if args.has("--continue-test"): get_tree().create_timer(2.0).timeout.connect(_continue_test)

## ux39: this build's ui_accept / ui_cancel carry only Enter / Space / Esc, so pad A never pressed a menu button
## and pad B never backed out. Add them (once; nothing in play listens to ui_accept / ui_cancel but the menus,
## the cutscene skip and Gizmart, which already take A as jump).
static func _pad_ui_actions() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		if not InputMap.has_action(pair[0]): continue
		var has := false
		for ev in InputMap.action_get_events(pair[0]):
			if ev is InputEventJoypadButton and ev.button_index == pair[1]: has = true
		if has: continue
		var j := InputEventJoypadButton.new(); j.button_index = pair[1]; j.device = -1
		InputMap.action_add_event(pair[0], j)

# ---------------------------------------------------------------- audio buses + settings
func _ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(AudioServer.bus_count)
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")

func _route_snd() -> void:
	for c in Snd.get_children():
		var bus := "SFX"
		if c is AudioStreamPlayer and Snd.music_players.has(c): bus = "Music"
		elif c == Snd.voice_player: bus = "Voice"
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).bus != bus: (c as AudioStreamPlayer).bus = bus
		elif c is AudioStreamPlayer3D and (c as AudioStreamPlayer3D).bus != bus: (c as AudioStreamPlayer3D).bus = bus

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k in settings: settings[k] = cf.get_value("settings", k, settings[k])
	# older saves stored aim assist as on/off
	if settings.aim_assist is bool: settings.aim_assist = 2 if settings.aim_assist else 0
	for k in CHOICES: settings[k] = clampi(int(settings[k]), 0, (CHOICES[k] as Array).size() - 1)
	if PCS.on():
		for k in PCS.CHOICES: settings[k] = clampi(int(settings[k]), 0, (PCS.CHOICES[k] as Array).size() - 1)
		settings.window_size = str(settings.window_size)
		PCS.load_keys(cf); Pad.load_cfg(cf)
		preload("res://scripts/level/firstrun281/firstrun281.gd").defaults(settings, cf)   # firstrun281: window and preset for this PC until saved
	_cli_settings()

## Test overrides: --set-<key>=<value>, e.g. --set-difficulty=spicy, --set-shake=0, --set-look=150 (not saved
## unless the settings menu is opened and closed). --no-play-options puts every choice row back to its default.
func _cli_settings() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--set-") or not a.contains("="): continue
		var k := a.substr(6, a.find("=") - 6).replace("-", "_")
		var v := a.substr(a.find("=") + 1)
		if not settings.has(k): push_warning("menus: no setting '%s'" % k); continue
		if _opts(k).size() > 0 and k != "window_size":
			var i: int = _opts(k).find(v.to_upper())
			settings[k] = clampi(i if i >= 0 else v.to_int(), 0, _opts(k).size() - 1)
		elif settings[k] is String: settings[k] = v
		elif settings[k] is bool: settings[k] = v in ["1", "on", "true", "yes"]
		else: settings[k] = v.to_float()
		print("[settings] %s = %s" % [k, settings[k]])
	if OS.get_cmdline_user_args().has("--no-play-options"):
		for k in CHOICE_DEFAULTS: settings[k] = CHOICE_DEFAULTS[k]

func _save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings: cf.set_value("settings", k, settings[k])
	if PCS.on(): PCS.save_keys(cf); Pad.save_cfg(cf)
	cf.save(SETTINGS_PATH)

static func _db(pct: float) -> float:
	return linear_to_db(maxf(pct, 0.001) / 100.0)

func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, _db(settings.master))
	AudioServer.set_bus_mute(0, settings.master <= 0.5)
	for pair in [["Music", "music"], ["SFX", "sfx"], ["Voice", "voice"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, _db(settings[pair[1]])); AudioServer.set_bus_mute(i, settings[pair[1]] <= 0.5)
	if Game.cam:
		Game.cam.mouse_sens = 0.0024 * settings.look / 100.0
		Game.cam.pad_sens = settings.look / 100.0
		Game.cam.invert_y = settings.invert_y
		if "aim_assist" in Game.cam: Game.cam.aim_assist = int(settings.aim_assist) > 0
		if "assist_strength" in Game.cam: Game.cam.assist_strength = [0.0, 0.5, 1.0, 1.5][int(settings.aim_assist)]
	if Game.hud and "subtitles" in Game.hud:
		Game.hud.subtitles = settings.subtitles
		Game.hud.sub_large = int(settings.sub_size) == 1; Game.hud.sub_solid = int(settings.sub_bg) == 1
	if cutscenes == null: cutscenes = get_parent().get_node_or_null("Cutscenes")
	if cutscenes and "sub_rt" in cutscenes and cutscenes.sub_rt:
		var fs := 36 if int(settings.sub_size) == 1 else 27
		cutscenes.sub_rt.add_theme_font_size_override("normal_font_size", fs); cutscenes.sub_rt.add_theme_font_size_override("italics_font_size", fs)
		cutscenes.sub.offset_top = -116 if fs > 27 else -92
	Game.shake_scale = [0.0, 0.5, 1.0][int(settings.shake)]
	Game.hitstop_reduced = int(settings.hitstop) == 1
	Game.reduce_flash = int(settings.flashing) == 1
	Pc127.apply(int(settings.vsync), int(settings.fps_cap))
	if Game.difficulty != int(settings.difficulty):
		Game.difficulty = int(settings.difficulty)
		if Game.combat and Game.combat.has_method("apply_difficulty"): Game.combat.apply_difficulty()
	if PCS.on(): PCS.apply(settings, get_tree())
	_route_snd()
	preload("res://scripts/level/set260/set260.gd").hold_mutes(cutscenes)   # set260: a cutscene rehearsal keeps its buses muted

func _process(dt: float) -> void:
	ui_t += dt
	if fps_label:
		fps_label.visible = PCS.on() and bool(settings.get("show_fps", false))
		fps_t -= dt
		if fps_label.visible and fps_t <= 0.0:
			fps_t = 0.5
			fps_label.text = "%d FPS  ·  %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(1.0, Engine.get_frames_per_second())]
	if not listening.is_empty(): listening.t += dt
	if state == "settings" and info_art: info_art.queue_redraw()
	if new_armed > 0.0:
		new_armed -= dt
		if new_armed <= 0.0 or (state == "title" and not new_btn.has_focus() and not _touch()): _disarm_new()
	for b in all_buttons:
		var bb := b as Button
		if not bb.is_visible_in_tree(): continue
		var was := float(bb.get_meta("f"))
		var now := move_toward(was, 1.0 if bb.has_focus() else 0.0, dt * 8.0)
		bb.set_meta("f", now)
		O1072.button(bb, was, now, ui_t)
	if state == "pause" and pause_art: O1072.card(self)
	route_t -= dt
	if route_t <= 0.0: route_t = 0.5; _route_snd(); _note_bots()
	# the cutscene player has its own subtitle label: hide it when subtitles are off
	if not settings.subtitles:
		if cutscenes == null: cutscenes = get_parent().get_node_or_null("Cutscenes")
		if cutscenes and "sub" in cutscenes and cutscenes.sub: cutscenes.sub.visible = false
	elif cutscenes and "sub" in cutscenes and cutscenes.sub: cutscenes.sub.visible = true
	if state == "title" and title_cam:
		cam_t += dt
		var a := cam_t * 0.05 + 2.4
		title_cam.global_position = Vector3(sin(a) * 52.0, 24.0 + sin(cam_t * 0.2) * 2.0, 34.0 + cos(a) * 52.0)
		title_cam.look_at(Vector3(4, 8, 6))

func _input(e: InputEvent) -> void:
	if not listening.is_empty():
		_listen_input(e); get_viewport().set_input_as_handled(); return
	if e.is_echo(): return
	if state == "settings" and not tab_ids.is_empty() and _tab_input(e): get_viewport().set_input_as_handled(); return
	# Alt+Enter: windowed <-> borderless, anywhere (saved like the DISPLAY tab's WINDOW MODE)
	if PCS.on() and PCS.pc() and e is InputEventKey and e.pressed and (e as InputEventKey).alt_pressed and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_set_opt("window_mode", 0 if int(settings.window_mode) != 0 else 1); _save_settings(); get_viewport().set_input_as_handled(); return
	if ux: _track_device(e)
	if e.is_action_pressed("pause"):
		match state:
			"":
				if _can_pause(): open_pause(); get_viewport().set_input_as_handled()
				else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # never trap the mouse (cutscenes etc.); a click recaptures it
			"pause": close_pause(); get_viewport().set_input_as_handled()
			"settings": _close_settings(); get_viewport().set_input_as_handled()
			"moves": _close_moves(); get_viewport().set_input_as_handled()
			"progress": _close_progress(); get_viewport().set_input_as_handled()
	elif state == "moves" and _moves_input(e):
		get_viewport().set_input_as_handled()
	elif state == "progress" and _progress_input(e):
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_cancel") and not (e is InputEventKey):
		# pad B backs out (Esc already handled as "pause")
		match state:
			"pause": close_pause(); get_viewport().set_input_as_handled()
			"settings": _close_settings(); get_viewport().set_input_as_handled()
			"moves": _close_moves(); get_viewport().set_input_as_handled()
			"progress": _close_progress(); get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	# alt-tab / clicking another window always frees the mouse
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# settings: AUDIO IN BACKGROUND off mutes the game while another window is in front
	if PCS.on() and not bool(settings.get("bg_audio", true)) and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		AudioServer.set_bus_mute(0, what == NOTIFICATION_APPLICATION_FOCUS_OUT or settings.master <= 0.5)

func _can_pause() -> bool:
	return not Game.input_locked and not get_tree().paused and Game.player != null

# ---------------------------------------------------------------- title
func _hold_intro() -> void:
	# keep the opening cutscene from starting until the player picks a game
	cutscenes = get_parent().get_node_or_null("Cutscenes")
	if cutscenes and cutscenes.has_method("_on_started") and Game.cutscene_started.is_connected(cutscenes._on_started):
		Game.cutscene_started.disconnect(cutscenes._on_started)
	Game.cutscene_started.connect(_on_cutscene_started)

func _on_cutscene_started(id: String) -> void:
	if id == "intro": held_intro = true

func _release_intro(play: bool) -> void:
	if Game.cutscene_started.is_connected(_on_cutscene_started): Game.cutscene_started.disconnect(_on_cutscene_started)
	if cutscenes and cutscenes.has_method("_on_started") and not Game.cutscene_started.is_connected(cutscenes._on_started):
		Game.cutscene_started.connect(cutscenes._on_started)
	if held_intro:
		held_intro = false
		if play and cutscenes and cutscenes.has_method("_on_started"): cutscenes._on_started("intro")
		else: Game.cutscene_finished.emit("intro")

func _show_title() -> void:
	state = "title"
	get_tree().paused = true
	Game.input_locked = true
	if Game.hud: hud_was = Game.hud.visible; Game.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_cam = Camera3D.new(); title_cam.fov = 60; title_cam.far = 2500; title_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://scripts/level/fix498/fix498.gd").drawn(title_cam)
	Game.main.add_child(title_cam); title_cam.current = true
	_process(0.0)
	Snd.music("title", 1.0)
	continue_btn.disabled = not FileAccess.file_exists(Game.SAVE_PATH)
	continue_btn.focus_mode = Control.FOCUS_NONE if continue_btn.disabled else Control.FOCUS_ALL
	title_root.visible = true
	title_root.modulate.a = 0.0
	title_root.create_tween().tween_property(title_root, "modulate:a", 1.0, 0.6)
	(continue_btn if not continue_btn.disabled else title_buttons.get_child(1)).grab_focus()
	if ux: _disarm_new(); _refresh_hints()
	preload("res://scripts/level/press561/press561.gd").start(self)      # press561: the level's first searches run while the title is up

func _start(continue_game: bool) -> void:
	if preload("res://scripts/level/o730/o730.gd").hold(self, continue_game): return   # o730: the looks still to be drawn first, behind the loading screen
	preload("res://scripts/level/title416/title416.gd").press(self)   # title416: the title view is kept for the dip
	if OS.get_cmdline_user_args().has("--mem-log"): print("[mem] %s pressed" % ("Continue" if continue_game else "New Game"))   # web/memtest.js phase marker
	Snd.play("ui_select", -4)
	if continue_game:
		Game.load_save()
		# the saved wallet shows as it is, not as "+1,240" just earned (the HUD snaps when it has no last value)
		if ux and Game.hud and "nut_last" in Game.hud: Game.hud.nut_last = -1
		_place_at_checkpoint()
	else:
		Game.reset_save()
		Game.reset_data()
	preload("res://scripts/level/f757/f757.gd").pressed(continue_game)     # f757: the panic is already on, or still to begin?
	preload("res://scripts/level/g780/g780.gd").pressed()
	if Game.combat and Game.combat.has_method("reload_from_save"): Game.combat.reload_from_save()
	# systems that built their pieces before the save was read (spy cams ...) catch up
	for c in get_parent().get_children():
		if c != Game.combat and c.has_method("reload_from_save"): c.reload_from_save()
	if continue_game: preload("res://scripts/level/f1011/f1011.gd").loaded(get_tree())     # f1011: the finds in the level that were built before the save was read
	Game.add_nuts(0)
	var col := get_parent().get_node_or_null("Collectibles")
	if col and col.has_method("refresh"): col.refresh()
	Game.save()
	var fade := func():
		var tw := title_root.create_tween(); tw.tween_property(title_root, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func(): title_root.visible = false)
	var b299: bool = continue_game and preload("res://scripts/level/boot299/boot299.gd").ON   # boot299: hold the title over the level's first-tick builds
	if not b299: fade.call()
	state = ""
	preload("res://scripts/level/flake277/flake277.gd").unpause(get_tree(), func(): return state == "")   # flake277: the starting press can't reach Vesk
	Game.input_locked = false
	if Game.hud: Game.hud.visible = hud_was
	if Game.cam and "camera" in Game.cam: Game.cam.camera.current = true
	if title_cam: title_cam.queue_free(); title_cam = null
	if not OS.get_cmdline_user_args().has("--no-capture"): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Snd.music("skyharbor", 2.0)
	preload("res://scripts/level/save207/save207.gd").started(self, continue_game)     # save207: an opening / cutscene a quit cut off plays
	_release_intro(not continue_game)
	if b299: preload("res://scripts/level/boot299/boot299.gd").hold_title(self, fade)
	preload("res://scripts/level/title416/title416.gd").started(self, continue_game)   # title416: dip to black, cut unseen, HUD fades in
	preload("res://scripts/level/o772/o772.gd").pressed(get_tree())   # o772: the first ticks a few a frame
	Game.mem_mark("New Game set up")

## Continue: put Vesk back on the last checkpoint he touched (saves from before this existed start at the beginning).
func _place_at_checkpoint() -> void:
	var cp = Game.data.get("checkpoint_pos")
	if Game.player == null: return
	var p: Vector3
	if cp is Array and cp.size() == 3: cp = preload("res://scripts/level/save207/save207.gd").safe_spot(self, Vector3(float(cp[0]), float(cp[1]), float(cp[2])))     # save207: a checkpoint, not an old spot
	if cp is Vector3: p = cp
	else:
		var fb = _fallback_checkpoint()
		if fb == null: return
		p = fb
	Game.player.respawn_pos = p
	Game.player.respawn_yaw = float(Game.data.get("checkpoint_yaw", Game.cam.yaw))
	Game.player.respawn()
	print("[menus] continue at checkpoint %s (%s)" % [p, FIND_AREAS[_area_at(p)].name if _area_at(p) >= 0 else "-"])

# ---------------------------------------------------------------- pause
func open_pause() -> void:
	if state != "": return
	state = "pause"
	preload("res://scripts/level/pause457/pause457.gd").opened()   # pause457: the time scale and the playing sounds, kept for the resume
	preload("res://scripts/level/menu500/menu500.gd").pause(get_tree())   # menu500: no freeze
	Game.input_locked = true
	Engine.time_scale = 1.0
	prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_root.visible = true
	pause_root.modulate.a = 0.0
	var to := Vector2.ONE * _fit(PAUSE_SIZE)
	pause_art.scale = to * 0.94
	var tw := pause_root.create_tween().set_parallel()
	tw.tween_property(pause_root, "modulate:a", 1.0, 0.12)
	tw.tween_property(pause_art, "scale", to, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pause_buttons.get_child(0).grab_focus()
	Snd.play("pause_in", -4)

func close_pause() -> void:
	if state != "pause": return
	state = ""
	pause_root.visible = false
	preload("res://scripts/level/pause457/pause457.gd").closed()   # pause457: time scale and held sounds back as they were
	preload("res://scripts/level/flake277/flake277.gd").unpause(get_tree(), func(): return state == "")   # flake277: the resuming press can't reach Vesk
	Game.input_locked = false
	Input.mouse_mode = prev_mouse if not OS.get_cmdline_user_args().has("--no-capture") else Input.MOUSE_MODE_VISIBLE
	Snd.play("ui_back", -6)

func _restart_checkpoint() -> void:
	close_pause()
	if Game.player: Game.player.respawn()
	if Game.combat: Game.combat.heal(Game.combat.max_hull)

func _quit_to_title() -> void:
	if preload("res://scripts/level/seams340/seams340.gd").hold_quit(self, _quit_to_title): return   # seams340: fade to black first, held over the reload
	Game.save()
	preload("res://scripts/level/pause457/pause457.gd").dropped()   # pause457: sounds held under the menu go with the scene
	preload("res://scripts/level/f789/f789.gd").quit()     # f789: the lines still waiting too
	Game.reset_data()     # the reloaded scene starts blank, like a fresh launch (Continue reads the file back)
	for n in Snd.loops: Snd.loop(n, false)     # held loops (grind, weld, heartbeat...) fade out under the title
	preload("res://scripts/level/story152/story152.gd").drop_old_links()     # story152: the old scene's autoload links go with it
	state = ""
	get_tree().paused = false
	Game.input_locked = false
	Engine.time_scale = 1.0
	var f265 := preload("res://scripts/level/flake265/flake265.gd")
	if f265.on(): get_tree().current_scene.process_mode = Node.PROCESS_MODE_DISABLED; f265.reload.call_deferred(get_tree())   # flake265: old scene freed with the reload, no gap
	else: get_tree().reload_current_scene()

# ---------------------------------------------------------------- settings
func _open_settings() -> void:
	settings_from = state
	if state == "title": title_root.visible = false
	elif state == "pause": pause_root.visible = false
	state = "settings"
	settings_root.visible = true
	_fit(SETTINGS_PC_SIZE if not tab_ids.is_empty() else SETTINGS_SIZE, settings_card)
	_sync_rows()
	var first := "difficulty"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--settings-focus="): first = a.substr(17)   # test shots
	var fc: Control = setting_rows.get(first, setting_rows.difficulty).ctl
	if not tab_ids.is_empty():
		fc = setting_rows.get(first, setting_rows.difficulty).ctl
		if first.begins_with("bind:") and bind_btns.has(first.substr(5) + ":2"):   # pad48 shots: --settings-focus=bind:<row>
			fc = bind_btns[first.substr(5) + ":2"]; first = "aim_assist"
		var want: String = tab_last if tab_last in tab_ids else tab_ids[0]
		if not setting_rows.has(first): first = "difficulty"
		if first != "difficulty": want = row_tab.get(first, want)
		for a in OS.get_cmdline_user_args(): if a.begins_with("--settings-tab="): want = a.substr(15)
		PCS.apply_keys(); _sync_binds()
		_show_tab(want if want in tab_ids else tab_ids[0], first == "difficulty")
		if first != "difficulty": fc.grab_focus()
		var fo := get_viewport().gui_get_focus_owner()
		if fo: fc = fo
	else: fc.grab_focus()
	# the card was hidden until now: scroll the focused row into view once it is laid out
	get_tree().process_frame.connect(func(): if fc.has_focus(): settings_scroll.ensure_control_visible(fc), CONNECT_ONE_SHOT)
	Snd.play("ui_select", -6)

func _close_settings() -> void:
	listening = {}
	_save_settings()
	settings_root.visible = false
	state = settings_from
	if state == "title":
		title_root.visible = true; title_buttons.get_child(2).grab_focus()
	else:
		state = "pause"; pause_root.visible = true; pause_buttons.get_child(1).grab_focus()
	Snd.play("ui_back", -6)

func _sync_rows() -> void:
	for k in setting_rows:
		var r: Dictionary = setting_rows[k]
		if r.ctl is HSlider: (r.ctl as HSlider).set_value_no_signal(settings[k]); r.val.text = (SLIDER_FMT.get(k, "%d%%") as String) % int(settings[k])
		elif _opts(k).size() > 0:
			(r.ctl as Button).text = _opts(k)[_idx(k)]; (r.ctl as Button).queue_redraw()
			(r.ctl as Button).disabled = k == "window_size" and int(settings.get("window_mode", 0)) != 0
			if (r.ctl as Button).disabled: (r.ctl as Button).text = "SCREEN SIZE"
			r.val.text = ""
			if CHOICE_HINTS.has(k) and settings_hint: settings_hint.text = CHOICE_HINTS[k][int(settings[k])]
		elif r.get("toggle", false): (r.ctl as Button).text = "ON" if settings[k] else "OFF"; (r.ctl as Button).queue_redraw(); r.val.text = ""
		else: (r.ctl as CheckButton).set_pressed_no_signal(settings[k]); r.val.text = "ON" if settings[k] else "OFF"

func _set_opt(k: String, v) -> void:
	settings[k] = v
	if PCS.on():
		if k == "gfx_preset": PCS.set_preset(settings, int(v))
		elif k in PCS.PRESET_ROWS: settings.gfx_preset = PCS.match_preset(settings)
		if k in ["window_mode", "window_size", "vsync", "fps_cap"]: PCS.apply_display(settings)
	_sync_rows()
	_apply_settings()
	if k in ["sfx", "master"]: Snd.play("ui_move", -4, 0.0, 0.08)
	elif k == "voice": Snd.bark("dodger", "rate", 1.0)
	elif k == "shake": FX.shake(0.9)
	elif CHOICES.has(k): Snd.play("ui_move", -6, 0.0, 0.05)

## --settings-test: opens the menu, steps every choice row with right / left key presses and a tap on
## its left third, then saves, reloads and prints what was applied.
func _settings_test() -> void:
	var old_file := FileAccess.get_file_as_bytes(SETTINGS_PATH) if FileAccess.file_exists(SETTINGS_PATH) else PackedByteArray()
	open_pause(); _open_settings()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for k in CHOICES:
		if not setting_rows.has(k): continue
		var b: Button = setting_rows[k].ctl
		b.grab_focus()
		var before := int(settings[k])
		for act in ["ui_right", "ui_right", "ui_left"]:
			var ev := InputEventAction.new(); ev.action = act; ev.pressed = true
			b.gui_input.emit(ev)
		var after_keys := int(settings[k])
		var tap := InputEventMouseButton.new(); tap.button_index = MOUSE_BUTTON_LEFT; tap.pressed = true; tap.position = Vector2(10, 10)
		b.gui_input.emit(tap)
		print("[settings-test] %s: %s -> keys %s -> tap-left %s (button reads '%s', %s px)" % [k, CHOICES[k][before], CHOICES[k][after_keys], CHOICES[k][int(settings[k])], b.text, b.size])
	_set_opt("difficulty", 2); _set_opt("shake", 0); _set_opt("flashing", 1)
	print("[settings-test] applied: difficulty %d max_hull %s shake x%.1f flash reduced %s hitstop reduced %s assist %s subs large %s" % [Game.difficulty,
		Game.combat.max_hull if Game.combat else "-", Game.shake_scale, Game.reduce_flash, Game.hitstop_reduced,
		Game.cam.assist_strength if Game.cam else "-", Game.hud.sub_large if Game.hud else "-"])
	if PCS.on(): _pc_settings_test()
	var keep := settings.duplicate()
	var keep_keys := PCS.keys.duplicate(true)
	_close_settings()
	for k in CHOICE_DEFAULTS: settings[k] = CHOICE_DEFAULTS[k]
	_load_settings()
	var same := true
	for k in keep: if keep[k] != settings[k]: same = false; print("[settings-test] reload mismatch ", k, " ", keep[k], " vs ", settings[k])
	if PCS.on() and str(keep_keys) != str(PCS.keys): same = false; print("[settings-test] reload mismatch keys ", keep_keys, " vs ", PCS.keys)
	print("[settings-test] saved and reloaded ok: ", same)
	# leave the player's real settings file as it was found
	if old_file.is_empty(): DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	else: FileAccess.open(SETTINGS_PATH, FileAccess.WRITE).store_buffer(old_file)
	get_tree().quit()

# ---------------------------------------------------------------- UI
func _label(size: int, color: Color, bold := true) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font if bold else body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0.04, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", 10 if bold else 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _box(bg: Color, border: Color, r := 14, bw := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(bw); s.set_corner_radius_all(r)
	s.content_margin_left = 22; s.content_margin_right = 22; s.content_margin_top = 10; s.content_margin_bottom = 10
	s.skew = Vector2(-0.12, 0)
	return s

func _button(text: String, cb: Callable, icon := "") -> Button:
	var b := Button.new(); b.text = text
	b.custom_minimum_size = Vector2(400, 62)
	b.add_theme_font_override("font", font); b.add_theme_font_size_override("font_size", 26)
	# the button is drawn by _draw_button in the HUD style; its own text and boxes stay invisible
	for k in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))
	var e := StyleBoxEmpty.new()
	for k in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(k, e)
	b.set_meta("icon", icon); b.set_meta("f", 0.0)
	b.draw.connect(_draw_button.bind(b))
	b.pressed.connect(cb)
	b.focus_entered.connect(func(): if state != "": Snd.play("ui_move", -10, 0.0, 0.0))
	b.mouse_entered.connect(func(): if not b.disabled: b.grab_focus())
	all_buttons.append(b)
	return b

## A menu button: a glossy slanted plate with an icon badge. The focused one slides right, warms to
## gold and gets a light sweep and a chevron.
func _draw_button(b: Button) -> void:
	var f: float = b.get_meta("f")
	var foc := b.has_focus()
	var a := 0.45 if b.disabled else 1.0
	var acc := CYAN.lerp(GOLD, f)
	if b.get_meta("warn", false): acc = Color(1.0, 0.5, 0.32)     # New Game armed over a save ("START OVER?")
	var r := Rect2(Vector2(10 + 14.0 * f, 6), b.size - Vector2(34, 12))
	HD.panel(b, r, acc, 12, 0.12, a, HD.PANEL_TOP.lerp(Color(0.6, 0.4, 0.1, 0.97), f), HD.PANEL_BOT.lerp(Color(0.3, 0.17, 0.03, 0.97), f))
	var cy := r.get_center().y
	if foc:
		var sw := fposmod(ui_t * 0.7, 1.5)
		if sw < 1.0:
			var x := r.position.x + 40 + (r.size.x - 80) * sw
			b.draw_colored_polygon(PackedVector2Array([Vector2(x - 10, r.end.y - 3), Vector2(x + 14, r.end.y - 3), Vector2(x + 24, r.position.y + 3), Vector2(x, r.position.y + 3)]), Color(1, 1, 1, 0.16 * sin(sw * PI)))
	var tx := r.position.x + 26
	var ic: String = b.get_meta("icon")
	if ic != "":
		var bc := Vector2(r.position.x + 26, cy)
		HD.badge(b, bc, 18, acc, a)
		HD.icon(b, ic, bc, 10.5, acc.lightened(0.2), a)
		tx = r.position.x + 58
	HD.text(b, font, Vector2(tx, cy + 9), b.text, 25, Color(0.86, 0.95, 1.0).lerp(Color(1, 0.97, 0.88), f), 0, 6, a)
	if f > 0.05:
		var bob := sin(ui_t * 6.0) * 3.0
		HD.icon(b, "dash", Vector2(r.end.x - 26 + bob, cy), 9, GOLD, f * a)

static func _full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)

static func _center(c: Control, size: Vector2, off := Vector2.ZERO) -> void:
	c.anchor_left = 0.5; c.anchor_right = 0.5; c.anchor_top = 0.5; c.anchor_bottom = 0.5
	c.offset_left = -size.x / 2 + off.x; c.offset_right = size.x / 2 + off.x
	c.offset_top = -size.y / 2 + off.y; c.offset_bottom = size.y / 2 + off.y

func _build_ui() -> void:
	font = HD.head_font()
	body = HD.body_font()
	layer = CanvasLayer.new(); layer.layer = 90; add_child(layer)
	# ---- title ----
	title_root = Control.new(); _full(title_root); title_root.visible = false; layer.add_child(title_root)
	var grad := GradientTexture2D.new(); grad.fill_from = Vector2(0, 0); grad.fill_to = Vector2(1, 0); grad.width = 64; grad.height = 4
	var gg := Gradient.new(); gg.set_color(0, Color(0.01, 0.03, 0.08, 0.88)); gg.set_color(1, Color(0.01, 0.03, 0.08, 0.0)); grad.gradient = gg
	var shade := TextureRect.new(); shade.texture = grad; _full(shade); shade.anchor_right = 0.62
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(shade)
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 0)
	tv.anchor_left = 0.06; tv.anchor_top = 0.12; tv.anchor_right = 0.6; tv.anchor_bottom = 0.95
	title_root.add_child(tv)
	var l1 := _label(56, Color(0.37, 0.95, 1.0)); l1.text = "UNLIKELY"
	var l2 := _label(104, Color(1, 0.72, 0.25)); l2.text = "HEROES"
	l2.add_theme_constant_override("outline_size", 18)
	var l3 := _label(22, Color(0.9, 0.95, 1.0), false); l3.text = "Episode 1  ·  SKYHARBOR"
	for l in [l1, l2, l3]: tv.add_child(l)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 46); tv.add_child(gap)
	title_buttons = VBoxContainer.new(); title_buttons.add_theme_constant_override("separation", 12); tv.add_child(title_buttons)
	continue_btn = _button("CONTINUE", func(): _start(true), "play")
	title_buttons.add_child(continue_btn)
	new_btn = _button("NEW GAME", _new_game_pressed, "star")
	title_buttons.add_child(new_btn)
	title_buttons.add_child(_button("SETTINGS", _open_settings, "sliders"))
	if not (ux and OS.has_feature("web")): title_buttons.add_child(_button("QUIT", func(): get_tree().quit(), "power"))   # (a browser tab can't be closed)
	for b in title_buttons.get_children(): (b as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; (b as Control).custom_minimum_size = Vector2(460, 62)
	if ux:
		title_info = _label(19, Color(0.85, 0.93, 1.0, 0.9), false)
		title_info.add_theme_constant_override("outline_size", 6)
		title_info.custom_minimum_size = Vector2(0, 40); title_info.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		title_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(title_info)
	var hint := _label(16 if not ux else 18, Color(0.8, 0.88, 0.95, 0.7 if not ux else 0.85), false)
	hint.text = "Arrows / stick to choose    Enter / A to select"
	title_hint = hint
	hint.anchor_left = 0.06; hint.anchor_top = 0.93; hint.anchor_right = 0.6; hint.anchor_bottom = 0.98
	title_root.add_child(hint)
	# ---- pause ----
	pause_root = Control.new(); _full(pause_root); pause_root.visible = false; layer.add_child(pause_root)
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.02, 0.05, 0.6); _full(dim); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_root.add_child(dim)
	pause_art = Control.new(); _center(pause_art, PAUSE_SIZE); pause_art.pivot_offset = PAUSE_SIZE * 0.5
	pause_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_art.draw.connect(_draw_pause)
	pause_root.add_child(pause_art)
	O1072.build(self)
	pause_buttons = VBoxContainer.new(); pause_buttons.add_theme_constant_override("separation", 10)
	pause_buttons.position = Vector2(14, 128); pause_buttons.size = Vector2(440, 380)
	pause_art.add_child(pause_buttons)
	pause_buttons.add_child(_button("RESUME", close_pause, "play"))
	pause_buttons.add_child(_button("SETTINGS", _open_settings, "sliders"))
	pause_buttons.add_child(_button("MOVES & BOT FILE" if Jobs.rows().is_empty() else "MOVES, BOTS & JOBS", _open_moves, "star"))
	if P39.on:
		progress_btn = _button("LEVEL PROGRESS", _open_progress, "washer")
		pause_buttons.add_child(progress_btn)
	pause_buttons.add_child(_button("RESTART FROM CHECKPOINT", _restart_checkpoint, "restart"))
	pause_buttons.add_child(_button("QUIT TO TITLE", _quit_to_title, "home"))
	if not (ux and OS.has_feature("web")): pause_buttons.add_child(_button("QUIT GAME", func(): Game.save(); get_tree().quit(), "power"))
	pause_buttons.add_theme_constant_override("separation", 6)
	# (seven buttons, on a desktop with QUIT GAME and LEVEL PROGRESS: a little shorter, to fit the backing)
	var bh := 58.0 if pause_buttons.get_child_count() <= 6 else U495.v(50.0, 52.0)
	if bh < 58.0: pause_buttons.add_theme_constant_override("separation", 4)
	for b in pause_buttons.get_children(): (b as Control).custom_minimum_size = Vector2(440, bh)
	# ---- settings ----
	if PCS.on():
		_build_settings_pc()
		_build_moves()
		if P39.on: _build_progress()
		return
	settings_root = Control.new(); _full(settings_root); settings_root.visible = false; layer.add_child(settings_root)
	var dim2 := ColorRect.new(); dim2.color = Color(0.0, 0.02, 0.05, 0.65); _full(dim2); dim2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(dim2)
	var sp := PanelContainer.new(); sp.add_theme_stylebox_override("panel", _panel_box())
	_center(sp, SETTINGS_SIZE); settings_root.add_child(sp); settings_card = sp
	sp.draw.connect(_draw_card.bind(sp))
	var outer := VBoxContainer.new(); outer.add_theme_constant_override("separation", 10); sp.add_child(outer)
	var st := _label(44, Color(1, 0.72, 0.25)); st.text = "SETTINGS"; st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; outer.add_child(st)
	# the rows scroll (drag on touch; the pad and keys scroll to the focused row)
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(700, 400); scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll); settings_scroll = scroll
	# a thumb-wide scroll bar in the HUD colours
	var vb := scroll.get_v_scroll_bar(); vb.custom_minimum_size.x = 16
	var trk := StyleBoxFlat.new(); trk.bg_color = Color(0.1, 0.18, 0.26, 0.8); trk.set_corner_radius_all(8)
	var grb := StyleBoxFlat.new(); grb.bg_color = Color(CYAN, 0.75); grb.set_corner_radius_all(8)
	var grh := grb.duplicate(); grh.bg_color = GOLD
	vb.add_theme_stylebox_override("scroll", trk)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: vb.add_theme_stylebox_override(k, grh if k != "grabber" else grb)
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 10); sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(sv)
	_section(sv, "GAMEPLAY")
	_choice_row(sv, "difficulty", "DIFFICULTY")
	settings_hint = _label(16, Color(0.8, 0.88, 0.95, 0.75), false); settings_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_hint.custom_minimum_size = Vector2(640, 0); sv.add_child(settings_hint)
	_section(sv, "CONTROLS")
	_slider_row(sv, "look", "LOOK SENSITIVITY", 20, 250)
	_check_row(sv, "invert_y", "INVERT LOOK Y")
	_choice_row(sv, "aim_assist", "AIM ASSIST")
	_section(sv, "SOUND")
	_slider_row(sv, "master", "MASTER VOLUME", 0, 100)
	_slider_row(sv, "music", "MUSIC VOLUME", 0, 100)
	_slider_row(sv, "sfx", "EFFECTS VOLUME", 0, 100)
	_slider_row(sv, "voice", "VOICE VOLUME", 0, 100)
	_section(sv, "ACCESSIBILITY")
	_check_row(sv, "subtitles", "SUBTITLES")
	_choice_row(sv, "sub_size", "TEXT SIZE" if A497.ON and not preload("res://scripts/device.gd").touch() else "SUBTITLE SIZE")
	_choice_row(sv, "sub_bg", "SUBTITLE BACKING")
	_choice_row(sv, "shake", "SCREEN SHAKE")
	_choice_row(sv, "hitstop", "HIT-STOP / SLOW-MO")
	_choice_row(sv, "flashing", "FLASHING LIGHTS")
	if not OS.has_feature("web"):
		_section(sv, "DISPLAY")
		_choice_row(sv, "vsync", "VSYNC")
		_choice_row(sv, "fps_cap", "FRAME RATE CAP")
	sv = outer
	var back := _button("BACK", _close_settings); back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sv.add_child(back)
	var sh := _label(15, Color(0.8, 0.88, 0.95, 0.7), false)
	sh.text = "Up / down to choose    Left / right to change    Esc / B to go back"
	if ux: settings_keys = sh; sh.add_theme_font_size_override("font_size", 17)
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sv.add_child(sh)

	_build_moves()
	if P39.on: _build_progress()

## Settings card: an empty box for the margins, with a HUD-style panel drawn behind its rows.
func _panel_box() -> StyleBox:
	var s := StyleBoxEmpty.new()
	s.content_margin_left = 40; s.content_margin_right = 40; s.content_margin_top = 26; s.content_margin_bottom = 28
	return s

func _draw_card(c: Control) -> void:
	HD.panel(c, Rect2(Vector2(8, 8), c.size - Vector2(16, 16)), CYAN, 20)

func _row(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 18); parent.add_child(h)
	var l := _label(22, Color(0.88, 0.95, 1.0)); l.text = text; l.custom_minimum_size = Vector2(290, 0); h.add_child(l)
	return h

func _focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = Color(0, 0, 0, 0); s.border_color = Color(1, 0.72, 0.25); s.set_border_width_all(3)
	s.set_corner_radius_all(8); s.expand_margin_left = 6; s.expand_margin_right = 6; s.expand_margin_top = 4; s.expand_margin_bottom = 4
	return s

func _slider_row(parent: Control, key: String, text: String, lo: float, hi: float, stp := 5.0) -> void:
	var h := _row(parent, text)
	if PCS.on(): h.custom_minimum_size.y = U495.v(48, 0)   # ui495: the same row height as the choice rows
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = stp; s.custom_minimum_size = Vector2(300 if PCS.on() else 260, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	s.scrollable = not P497.ON      # pad497: the wheel scrolls the page, not the setting
	var track := StyleBoxFlat.new(); track.bg_color = Color(0.1, 0.18, 0.26); track.set_corner_radius_all(5)
	track.content_margin_top = 5; track.content_margin_bottom = 5
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.37, 0.95, 1.0); fill.set_corner_radius_all(5)
	fill.content_margin_top = 5; fill.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track); s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill); s.add_theme_stylebox_override("focus", _focus_box())
	h.add_child(s)
	var v := _label(22, Color(1, 0.85, 0.4)); v.custom_minimum_size = Vector2(80, 0); v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	s.value_changed.connect(func(x): _set_opt(key, x))
	s.mouse_entered.connect(func(): s.grab_focus())
	s.focus_entered.connect(_info_for.bind(key))
	setting_rows[key] = { ctl = s, val = v }

func _section(parent: Control, text: String) -> void:
	var l := _label(18, Color(1, 0.72, 0.25, 0.85)); l.text = text; parent.add_child(l)

## A choice row: one wide button showing the value. Tap / A / Enter steps forward, left / right step
## either way, and a tap on its left third steps back, so it works the same with a thumb.
func _choice_row(parent: Control, key: String, text: String) -> void:
	var h := _row(parent, text)
	var b := Button.new(); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(300, 48)
	b.add_theme_font_override("font", font); b.add_theme_font_size_override("font_size", 22)
	for c in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	var e := StyleBoxEmpty.new()
	for c in ["normal", "hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(c, e)
	b.draw.connect(func():
		var foc := b.has_focus()
		var r := Rect2(Vector2(4, 4), b.size - Vector2(8, 8))
		HD.panel(b, r, GOLD if foc else CYAN, 10, 0.0, 0.45 if b.disabled else 1.0)
		var cy := r.get_center().y
		HD.text(b, font, Vector2(r.position.x + 20, cy + 8), "<", 24, Color(GOLD if foc else CYAN, 0.9), 0, 5)
		HD.text(b, font, Vector2(r.end.x - 20, cy + 8), ">", 24, Color(GOLD if foc else CYAN, 0.9), 2, 5)
		HD.text(b, font, Vector2(r.get_center().x, cy + 8), b.text, 22, Color(1, 0.9, 0.55) if foc else Color(0.9, 0.96, 1.0), 1, 5))
	var step := func(d: int):
		if b.disabled: return
		var n: int = _opts(key).size()
		var i := posmod(_idx(key) + d, n)
		_set_opt(key, _opts(key)[i] if key == "window_size" else i)
	b.gui_input.connect(func(ev: InputEvent):
		if ev.is_action_pressed("ui_left") and not ev.is_echo(): step.call(-1); b.accept_event()
		elif ev.is_action_pressed("ui_right") and not ev.is_echo(): step.call(1); b.accept_event()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			# (taps arrive here too, as emulated mouse clicks)
			b.grab_focus(); step.call(-1 if ev.position.x < b.size.x / 3.0 else 1); b.accept_event())
	b.pressed.connect(func(): step.call(1))   # keys / pad accept (mouse and touch are taken above)
	b.focus_entered.connect(func(): b.queue_redraw(); if CHOICE_HINTS.has(key) and settings_hint: settings_hint.text = CHOICE_HINTS[key][int(settings[key])])
	b.focus_entered.connect(_info_for.bind(key))
	b.focus_exited.connect(b.queue_redraw)
	b.mouse_entered.connect(func(): b.grab_focus())
	h.add_child(b)
	var v := _label(22, Color(1, 0.85, 0.4)); v.custom_minimum_size = Vector2(40, 0); h.add_child(v)
	setting_rows[key] = { ctl = b, val = v }

func _check_row(parent: Control, key: String, text: String) -> void:
	var h := _row(parent, text)
	var c := CheckButton.new(); c.focus_mode = Control.FOCUS_ALL; c.custom_minimum_size = Vector2(260, 34)
	c.add_theme_stylebox_override("focus", _focus_box())
	h.add_child(c)
	var v := _label(22, Color(1, 0.85, 0.4)); v.custom_minimum_size = Vector2(80, 0); v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	c.toggled.connect(func(on): _set_opt(key, on))
	c.mouse_entered.connect(func(): c.grab_focus())
	c.focus_entered.connect(_info_for.bind(key))
	setting_rows[key] = { ctl = c, val = v }

# ---------------------------------------------------------------- pause screen art
## The pause screen: a header plate, the buttons on the left and a status card on the right with
## the current objective, sprockets, collectibles and the weapons you own (emblem, level, ammo).
func _draw_emblem(ci: CanvasItem, vb: Vector2) -> void:
	HD.badge(ci, vb, 28, GOLD)
	HD.icon(ci, U495.hero(), vb + Vector2(0, U495.v(2, 0)), U495.v(20, 22), Color(0.95, 0.62, 0.3))

func _draw_pause() -> void:
	var ci := pause_art
	var W := PAUSE_SIZE.x
	# header
	var hr := Rect2(6, 6, W - 12, 80)
	HD.panel(ci, hr, GOLD, 18, 0.0)
	if not O1072.ON: _draw_emblem(ci, Vector2(56, 46 + sin(ui_t * 2.2) * 2.0))
	HD.text(ci, font, Vector2(102, 66), "PAUSED", 50, Color(1, 0.88, 0.5), 0, 8)
	HD.text(ci, font, Vector2(W - 34, 44), "SKYHARBOR", 28, CYAN, 2, 6)
	HD.text(ci, body, Vector2(W - 34, 68), "EPISODE 1", 15, Color(0.8, 0.88, 1.0), 2, 4)
	# left column backing (buttons sit on it)
	HD.panel(ci, Rect2(6, 112, 460, 406), CYAN, 18, 0.0, 0.9)
	# right status card
	var cr := Rect2(492, 112, W - 498, 406)
	HD.panel(ci, cr, CYAN, 18, 0.0)
	var x0 := cr.position.x + 26
	HD.icon(ci, "flag", Vector2(x0 + 12, cr.position.y + 34), 14, GOLD)
	HD.text(ci, font, Vector2(x0 + 36, cr.position.y + 42), "CURRENT JOB", 20, GOLD, 0, 5)
	if not Jobs.rows().is_empty():   # side jobs done (the list is on the MOVES page's SIDE JOBS tab)
		var jd: Vector2i = Jobs.done_count()
		var jw := HD.text(ci, font, Vector2(cr.end.x - 26, cr.position.y + 42), "SIDE JOBS %d/%d" % [jd.x, jd.y], 20, Color(0.55, 1.0, 0.55), 2, 5)
		HD.icon(ci, "star", Vector2(cr.end.x - 40 - jw, cr.position.y + 34), 12, Color(0.55, 1.0, 0.55))
	var obj := ""
	if Game.hud and "obj_text" in Game.hud: obj = Game.hud.obj_text
	if obj == "": obj = "Explore Skyharbor."
	var oy := 76.0 if not ux else U495.v(69.0, 72.0)
	ci.draw_multiline_string_outline(body, Vector2(x0, cr.position.y + oy), obj, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 52, 20, 2, HD.capped_outline(20, 5), HD.INK)
	ci.draw_multiline_string(body, Vector2(x0, cr.position.y + oy), obj, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 52, 20, 2, Color(0.92, 0.97, 1.0))
	var ty := 142.0
	if ux:
		# where am I: the area, its finds and every find so far
		var wl := _where_line()
		var wy := cr.position.y + U495.v(127, 124)
		HD.icon(ci, "flag", Vector2(x0 + 8, wy - 6), 9, CYAN)
		var wx := x0 + 24 + HD.text(ci, font, Vector2(x0 + 24, wy), "YOU'RE IN  " + wl[0], 17, CYAN, 0, 5)
		for k in [1, 2]:
			if wl[k] == "": continue
			ci.draw_circle(Vector2(wx + 14, wy - 6), 3, Color(CYAN, 0.6))
			wx += 28 + HD.text(ci, font, Vector2(wx + 28, wy), wl[k], 17, Color(0.55, 1.0, 0.55) if k == 1 else Color(0.85, 0.92, 1.0), 0, 5)
		ci.draw_line(Vector2(x0, cr.position.y + 138), Vector2(cr.end.x - 26, cr.position.y + 138), Color(CYAN, 0.35), 2.0)
		ty = 150.0
	else:
		ci.draw_line(Vector2(x0, cr.position.y + 124), Vector2(cr.end.x - 26, cr.position.y + 124), Color(CYAN, 0.35), 2.0)
	# three stat tiles
	var tiles := [["sprocket", GOLD, _thousands(Game.nuts()), "SPROCKETS"]]
	var counts: Array = Game.hud.collect_counts if Game.hud and "collect_counts" in Game.hud else []
	for k in counts:
		tiles.append(preload("res://scripts/level/prog288/prog288.gd").tile(k))     # prog288: a nib count has no total

	var tw := (cr.size.x - 52 - 16.0 * (tiles.size() - 1)) / maxf(1.0, tiles.size())
	for i in tiles.size():
		var tl: Array = tiles[i]
		var r := Rect2(x0 + i * (tw + 16), cr.position.y + ty, tw, 84 if ty < 150.0 else 80)
		HD.panel(ci, r, tl[1], 12, 0.0, 0.95)
		var bc := Vector2(r.position.x + 38, r.get_center().y)
		HD.badge(ci, bc, 22, tl[1])
		if O1072.ON and tl[0] == "sprocket": O1072.gear(bc, tl[1])
		else: HD.icon(ci, tl[0], bc, 14, tl[1], 1.0, ui_t * 0.8 if tl[0] == "sprocket" else 0.0)
		preload("res://scripts/level/prog288/prog288.gd").draw_tile_text(ci, font, body, r, tl)     # prog288: shrinks to fit four tiles
	# arsenal
	HD.icon(ci, "ammo", Vector2(x0 + 10, cr.position.y + 262), 12, CYAN)
	HD.text(ci, font, Vector2(x0 + 32, cr.position.y + 270), "ARSENAL", 20, CYAN, 0, 5)
	_draw_upgrades(ci, Vector2(cr.end.x - 26, cr.position.y + 262))
	var c := Game.combat
	if c == null or not "ORDER" in c: return
	var n: int = c.ORDER.size()
	var sw := (cr.size.x - 52 - 12.0 * (n - 1)) / n
	for i in n:
		var id: String = c.ORDER[i]
		var owned: bool = c.usable(id)
		var col: Color = c.weapon_color(id) if owned else Color(0.5, 0.55, 0.62)
		var r := Rect2(x0 + i * (sw + 12), cr.position.y + 286, sw, 100)
		HD.panel(ci, r, col, 12, 0.0, 0.95 if owned else 0.6)
		var nm: String = c.weapon_name(id) if owned else "LOCKED"
		var ns := 16
		while ns > 11 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x > sw - 22: ns -= 1
		HD.text(ci, font, Vector2(r.position.x + 12, r.position.y + 26), nm, ns, col.lightened(0.2) if owned else Color(0.65, 0.7, 0.78), 0, 5)
		var bc := Vector2(r.position.x + 32, r.position.y + 64)
		HD.badge(ci, bc, 18, col, 1.0 if owned else 0.7)
		HD.icon(ci, HD.weapon_icon(id) if owned else "lock", bc, 11, col if owned else Color(0.72, 0.76, 0.82), 1.0 if owned else 0.8)
		var tx := r.position.x + 62
		if owned:
			var lv: int = c.level(id)
			HD.text(ci, font, Vector2(tx, r.position.y + 64), "V%d" % lv, 19, GOLD if lv >= 5 else Color.WHITE, 0, 5)
			var am := "HEAT" if not c.uses_ammo(id) else "%d/%d" % [c.ammo(id), c.max_ammo(id)]
			HD.text(ci, body, Vector2(r.end.x - 12, r.position.y + 63), am, 13, Color(0.8, 0.88, 1.0), 2, 4)
			var f := 1.0 if not c.uses_ammo(id) else clampf(float(c.ammo(id)) / maxf(1.0, c.max_ammo(id)), 0.0, 1.0)
			var br := Rect2(tx, r.position.y + 74, r.end.x - 12 - tx, 7)
			ci.draw_colored_polygon(HD.rrect(br.grow(1.5), 4), HD.INK)
			ci.draw_colored_polygon(HD.rrect(br, 3), HD.SLOT)
			if f > 0.01: ci.draw_colored_polygon(HD.rrect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), 3), col)
		else:
			HD.text(ci, body, Vector2(tx, r.position.y + 60), "At Gizmart", 13, Color(0.7, 0.75, 0.82), 0, 4)
	# controls hint under the card
	var pad: bool = Game.player != null and "using_pad" in Game.player and Game.player.using_pad
	if ux: pad = ui_dev == 1
	var hy := PAUSE_SIZE.y - 70
	var x := 24.0
	var keys := [["A" if pad else ("ENTER" if U495.on() else "Enter"), "SELECT"], ["B" if pad else ("ESC" if U495.on() else "Esc"), "RESUME"]]
	if ux and _touch(): keys = [["TAP", "A BUTTON TO PICK IT"]]
	for pair in keys:
		var kw := 36.0 if pad else maxf(34.0, font.get_string_size(pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18.0)
		HD.keycap(ci, Vector2(x + kw * 0.5, hy), pair[0], pad)
		x += kw + 10
		x += HD.text(ci, font, Vector2(x, hy + 7), pair[1], 18, Color(0.9, 0.96, 1.0), 0, 5) + 30

## Vesk's upgrades (systems/upgrades.gd) as a strip of emblems, right-aligned at `at` (the
## owned ones lit, the rest dim), with a "KIT 3/7" count.
func _draw_upgrades(ci: CanvasItem, at: Vector2) -> void:
	const Upg := preload("res://scripts/systems/upgrades.gd")
	if Upg.is_off(): return
	var ids: Array = Upg.ITEMS.keys()
	var x := at.x - 15.0
	for i in range(ids.size() - 1, -1, -1):
		var it: Dictionary = Upg.ITEMS[ids[i]]
		var own: bool = Upg.on(ids[i])
		var col: Color = it.color if own else Color(0.42, 0.47, 0.55)
		HD.badge(ci, Vector2(x, at.y), 15, col, 1.0 if own else 0.4)
		Upg.draw_icon(ci, it.icon if own else "lock", Vector2(x, at.y), 9.5 if own else 7.0, col, 1.0 if own else 0.55)
		x -= 35.0
	HD.text(ci, font, Vector2(x + 6, at.y + 7), "UPGRADES %d/%d" % [Upg.owned().size(), ids.size()], 16, GOLD, 2, 4)

static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

# ---------------------------------------------------------------- moves list + bot file
## Pause > MOVES & BOT FILE: every move with the buttons for the device in use right now (touch
## buttons, pad buttons or keys) and a line on what it does; and a tip for each bot Vesk has met
## (a bot counts as met once it has been within 35 m of him; remembered in the save as "seen:<kind>").
## Left / right (or the tabs) switch pages, up / down (or a drag) scroll, Esc / B goes back.
## `--moves-menu` opens it after a moment and prints what it built (headless check).

## [name, icon, button tokens, description]; "@x" tokens are actions drawn as keys, the rest small words
const MOVES := [
	["JUMP + JETPACK", "up", ["@jump", "x2"], "Hop, then press again in the air to fire the jetpack for a second jump."],
	["GLIDE", "jet", ["@jump", "hold"], "After the jetpack jump, keep holding jump to glide down slowly."],
	["DASH", "dash", ["@dash"], "A quick burst along the ground or through the air."],
	["LONG JUMP", "dash", ["@dash", "then", "@jump"], "Jump straight out of a running dash to fly much further."],
	["SLIDE", "dash", ["@dash", "hold"], "Keep holding dash as a dash ends: slide under low gaps and pick up speed downhill. Jump out to keep it."],
	["WRENCH VAULT", "dash", ["@dash", "into a crate"], "Dash or slide into a waist-high crate or railing: Vesk vaults it and keeps his speed."],
	["WALL KICK", "up", ["@jump", "at a wall"], "Out of jumps against a wall? Jump again to kick off it. Bounce between two close walls to climb."],
	["PERFECT LANDING", "star", ["@jump", "as you land"], "Jump the moment you touch down to keep your speed, and a little more."],
	["RAIL GRIND", "bolt", ["land on a rail", "@dash"], "Land on or run onto a glowing rail to grind along it. Dash on the rail for a burst of speed."],
	["RAIL HOP", "bolt", ["@stick", "+", "@jump"], "Steer sideways as you jump off a rail to hop across to a rail beside it."],
	["RAIL POP", "bolt", ["@jump", "at the end"], "Jump right at the end of a rail for an extra burst of speed and height."],
	["HOOK SWING", "flag", ["@hook", "then", "@jump"], "Near a hook ring, latch on and swing. Jump to let go and fly on."],
	["WRENCH COMBO", "hull", ["@melee", "x3"], "Three swings in a row: the third is a spinning finisher."],
	["AIR SLAM", "hull", ["@melee", "high up"], "Swing high in the air to plunge down with a shockwave."],
	["STOMP", "hull", ["land on a bot"], "Come down on a ground bot from above to stomp it."],
	["CLOSE CALL", "dash", ["@dash", "through a shot"], "Dash through a shot at the last moment: time slows for a breath."],
	["RETURN TO SENDER", "boss", ["@melee", "a Scrap Roller"], "Wrench a Scrap Roller to bat it away: it blows up on the next bot it hits."],
	["DODGER PING", "dodger", ["@ping", "when charged"], "Once Dodger flies: marks bots, stuns flyers, reveals hidden finds and shows the way when you're lost. Fight and explore to charge it."],
]
## [seen key, name, colour, how to beat it]
const BOTS := [
	["roller", "SCRAP ROLLER", Color(1.0, 0.55, 0.3), "Rolls at you and blows up. Step out of the red ring, or wrench it back at its friends."],
	["plated", "PLATED ROLLER", Color(0.75, 0.8, 0.9), "Bolts just TINK off. Crack the plates with a heavy hit (wrench, stomp, air slam, lobber), then finish it."],
	["hornet", "TIN HORNET", Color(1.0, 0.8, 0.3), "Circles and shoots. When its red aim line freezes, sidestep or jump. Hit it while it charges to stagger it."],
	["welder", "SPOT WELDER", Color(0.55, 0.85, 1.0), "Welds a line along the floor at you: hop the bead or step off the chalk. After three seams it overheats: wrench it then."],
	["patch", "PATCH DRONE", Color(0.45, 1.0, 0.88), "Tapes itself to another bot: patches it up and soaks up your bolts. Hit the drone first (one hit snaps the tape), or wrench the bot to pop the bubble."],
	["hoarder", "SCRAP HOARDER", Color(0.55, 0.8, 1.0), "Hides behind a wall of magnet scrap: bolts CLANK off the front. Get around the side, wrench the wall apart, or dodge its throw (leave the red rings) and hit it while its magnet is empty."],
	["crew", "WORK CREW", Color(1.0, 0.75, 0.25), "Three hard-hats build barricades and fire rivets over them. Get around the side, and move when a hat lamp flares."],
	["chief", "CREW CHIEF", Color(1.0, 0.45, 0.3), "Runs a squad. Step out of its red charge lane: if it hits a wall it is dazed and takes double damage."],
	["crane", "CRANE BOT", Color(1.0, 0.35, 0.3), "Leave the red ring before the magnet drops, and wrench its Scrap Rollers back into the crane for big damage."],
]
## per device: keyboard, pad, touch
## the action whose bound key the moves page shows for a KEYS entry (settings key bindings)
const KEY_ACTIONS := { jump = "jump", dash = "dash", melee = "melee", hook = "hook", ping = "dodger_ping", fire = "fire" }
const KEYS := {
	jump = ["Space", "A", "JUMP"], dash = ["Shift", "B", "DASH"], melee = ["F", "X", "HIT"], hook = ["E", "Y", "USE"],
	ping = ["R", "RB", "PING"], stick = ["A / D", "L-STICK", "STICK"], fire = ["CLICK", "RT", "FIRE"],
	swap = ["1-4", "LB", "WEAPON"],
}
## taught along the way (systems/teach.gd): listed once learned. [hint key, row]; a weapon's trick shows
## once the weapon is owned
const LEARNED := [
	["hazards", ["HAZARDS", "star", ["@melee", "or shoot"], "Fuel cans, steam grates, hanging crates and magnet cranes fight for you: set one off when bots crowd it."]],
]
const TRICKS := {
	"arc_lancer": ["VENT LANCE", "bolt", ["@fire", "hold, let go"], "Fire till the Arc Lancer runs hot, then let go: the stored heat goes out as one big lance."],
	"scatter_bloom": ["PETAL PUNCH", "dash", ["@fire", "up close"], "Blast a bot point-blank with the Scatter Bloom to shove it (and its friends) back."],
	"thump_lobber": ["AIRBURST", "star", ["@fire", "again"], "Press fire again while a thump-bomb is in the air to pop it over the bots' heads."],
	"seeker_hive": ["HIVE LOCK", "star", ["@fire", "hold, let go"], "Hold fire on bots to lock on, then let go to send Seeker Hive drones after every lock."],
}

## the MOVES page: every basic move, then the weapon tricks for weapons owned and what has been taught since
func _move_rows() -> Array:
	var rows: Array = MOVES.duplicate()
	rows.append_array(T27.move_rows())   # teach27: rattle, coil quench, swing cancel, quick draw
	for id in TRICKS:
		if Game.combat and "sec_off" in Game.combat and Game.combat.sec_off.has(id): continue
		if Game.has(id) or id == "arc_lancer": rows.append(T27.trick_row(id, TRICKS[id]))
	for l in LEARNED:
		if Game.data.collected.get("hint:" + str(l[0]), false): rows.append(l[1])
	return rows

var moves_root: Control
var moves_scroll: ScrollContainer
var moves_list: VBoxContainer
var moves_tab := "moves"
var moves_tabs: Array = []
var moves_dev := 0
var moves_hint: Label
var _rows_drawn := 0      # (for --moves-menu)

func _build_moves() -> void:
	moves_root = Control.new(); _full(moves_root); moves_root.visible = false; layer.add_child(moves_root)
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.02, 0.05, 0.7); _full(dim); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moves_root.add_child(dim)
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", _panel_box())
	_center(card, MOVES_SIZE); moves_root.add_child(card); moves_card = card
	card.draw.connect(_draw_card.bind(card))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); card.add_child(v)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 12); v.add_child(top)
	var tabs := [["MOVES", "moves", "up"], ["BOT FILE", "bots", "boss"]]
	if not Jobs.rows().is_empty(): tabs.append(["SIDE JOBS", "jobs", "flag"])   # systems/side_jobs.gd
	for t in tabs:
		var b := _button(t[0], _moves_show.bind(t[1]), t[2]); b.custom_minimum_size = Vector2(300 if tabs.size() < 3 else 262, 58)
		b.set_meta("tab", t[1]); top.add_child(b); moves_tabs.append(b)
	var fill := Control.new(); fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(fill)
	var back := _button("BACK", _close_moves, "home"); back.custom_minimum_size = Vector2(240, 58); top.add_child(back)
	moves_scroll = ScrollContainer.new(); moves_scroll.custom_minimum_size = Vector2(1090, 520)
	moves_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	moves_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(moves_scroll)
	U495.bar(moves_scroll, CYAN, GOLD)
	moves_list = VBoxContainer.new(); moves_list.add_theme_constant_override("separation", 8)
	moves_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moves_scroll.add_child(moves_list)
	var hint := _label(15, Color(0.8, 0.88, 0.95, 0.7), false)
	moves_hint = hint
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(hint)

## 0 keyboard, 1 pad, 2 touch
func _device() -> int:
	if ux: return ui_dev
	if preload("res://scripts/device.gd").touch(): return 2
	if Game.player != null and "using_pad" in Game.player and Game.player.using_pad: return 1
	return 0

func _open_moves() -> void:
	if state != "pause": return
	state = "moves"
	pause_root.visible = false
	moves_root.visible = true
	_fit(MOVES_SIZE, moves_card)
	_moves_show(moves_tab)
	Snd.play("ui_select", -6)

func _close_moves() -> void:
	moves_root.visible = false
	state = "pause"; pause_root.visible = true; pause_buttons.get_child(2).grab_focus()
	Snd.play("ui_back", -6)

func _moves_show(tab: String) -> void:
	moves_tab = tab
	moves_dev = _device()
	moves_hint.text = ["Left / right: page    Up / down or mouse wheel: scroll    Esc: back", Pad.fill("D-pad left / right: page    Up / down: scroll    {ui_cancel}: back"), "Tap a tab to switch pages    Drag to scroll    BACK to return"][moves_dev]
	for c in moves_list.get_children(): c.queue_free()
	var rows: Array = _move_rows() if tab == "moves" else (_bot_rows() if tab == "bots" else Jobs.rows())
	for i in rows.size():
		var row := Control.new(); row.custom_minimum_size = Vector2(1070, 100)
		row.mouse_filter = Control.MOUSE_FILTER_PASS   # drags fall through to the scroll (touch)
		row.draw.connect((_draw_move_row if tab == "moves" else (_draw_bot_row if tab == "bots" else _draw_job_row)).bind(row, rows[i]))
		moves_list.add_child(row)
	moves_scroll.scroll_vertical = 0
	for b in moves_tabs:
		if b.get_meta("tab") == tab: (b as Button).grab_focus()

## up / down scroll, left / right switch pages (focus stays on the tab buttons)
func _moves_input(e: InputEvent) -> bool:
	if e.is_action_pressed("ui_down"): moves_scroll.scroll_vertical += 96; return true
	if e.is_action_pressed("ui_up"): moves_scroll.scroll_vertical -= 96; return true
	if e.is_action_pressed("ui_right") or e.is_action_pressed("ui_left"):
		var ids: Array = moves_tabs.map(func(b): return b.get_meta("tab"))
		var k := ids.find(moves_tab) + (1 if e.is_action_pressed("ui_right") else -1)
		_moves_show(ids[posmod(k, ids.size())]); Snd.play("ui_move", -8); return true
	return false

func _draw_move_row(row: Control, m: Array) -> void:
	_rows_drawn += 1
	var r := Rect2(Vector2(4, 4), row.size - Vector2(8, 8))
	HD.panel(row, r, CYAN, 12, 0.0, 0.92)
	var bc := Vector2(r.position.x + 40, r.get_center().y)
	HD.badge(row, bc, 24, GOLD)
	HD.icon(row, m[1], bc, 14, GOLD)
	var dy := U495.row_dy(body, m[3], 640, 17)
	HD.text(row, font, Vector2(r.position.x + 80, r.position.y + 32 + dy), m[0], 23, Color(1, 0.88, 0.5), 0, 6)
	_wrap(row, m[3], Vector2(r.position.x + 80, r.position.y + 58 + dy), 640, 17)
	# the buttons, right-aligned: keycaps for actions, small words between
	var pad := moves_dev == 1
	var parts := []
	var w := 0.0
	for t in m[2]:
		var s: String = t
		if s.begins_with("@"):
			var k: String = KEYS[s.substr(1)][moves_dev]
			if moves_dev == 0 and PCS.on() and KEY_ACTIONS.has(s.substr(1)): k = PCS.label(KEY_ACTIONS[s.substr(1)], k)
			elif moves_dev == 0 and PCS.on(): k = P497.moves_key(s.substr(1), k)
			elif moves_dev == 1 and not preload("res://scripts/pad.gd").old():   # pad48: the button the action is on now (rebindable)
				var pa: String = { swap = "weapon_wheel", stick = "" }.get(s.substr(1), KEY_ACTIONS.get(s.substr(1), ""))
				if pa != "": k = preload("res://scripts/pad.gd").btn(pa)
			var kw := 36.0 if pad and (k in ["A", "B", "X", "Y"] or k.begins_with("DPAD_")) else maxf(34.0, font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 18.0)
			parts.append([true, k, kw]); w += kw + 10
		else:
			var tw := body.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			parts.append([false, s, tw]); w += tw + 10
	var x := r.end.x - 20 - w
	var cy := r.get_center().y
	for p in parts:
		if p[0]: HD.keycap(row, Vector2(x + p[2] * 0.5, cy), p[1], pad)
		else: HD.text(row, body, Vector2(x, cy + 6), p[1], 16, Color(0.85, 0.92, 1.0), 0, 4)
		x += p[2] + 10

func _draw_bot_row(row: Control, b: Array) -> void:
	_rows_drawn += 1
	var met := bot_seen(b[0])
	var r := Rect2(Vector2(4, 4), row.size - Vector2(8, 8))
	var col: Color = b[2] if met else Color(0.5, 0.55, 0.62)
	HD.panel(row, r, col, 12, 0.0, 0.92 if met else 0.6)
	var bc := Vector2(r.position.x + 40, r.get_center().y)
	HD.badge(row, bc, 24, col, 1.0 if met else 0.7)
	HD.icon(row, "boss" if met else "lock", bc, 14, col)
	var tip: String = b[3] if met else "Not met yet. Its tips go here once you run into one."
	var dy := U495.row_dy(body, tip, 960, 17)
	HD.text(row, font, Vector2(r.position.x + 80, r.position.y + 32 + dy), b[1] if met else "? ? ?", 23, col.lightened(0.25), 0, 6)
	_wrap(row, tip, Vector2(r.position.x + 80, r.position.y + 58 + dy), 960, 17)

## a side job (systems/side_jobs.gd rows()): done / gold / to do, where it is, its best and its targets
func _draw_job_row(row: Control, j: Dictionary) -> void:
	_rows_drawn += 1
	var r := Rect2(Vector2(4, 4), row.size - Vector2(8, 8))
	var col: Color = GOLD if j.gold else (Color(0.55, 1.0, 0.55) if j.done else CYAN)
	HD.panel(row, r, col, 12, 0.0, 0.92)
	var bc := Vector2(r.position.x + 40, r.get_center().y)
	HD.badge(row, bc, 24, col)
	HD.icon(row, "star" if j.gold else j.icon, bc, 14, col)
	var dy := U495.row_dy(body, j.goal, 640, 17)
	var w := HD.text(row, font, Vector2(r.position.x + 80, r.position.y + 32 + dy), j.name, 23, col.lightened(0.25), 0, 6)
	HD.text(row, body, Vector2(r.position.x + 92 + w, r.position.y + 31 + dy), j.where.to_upper(), 15, Color(0.8, 0.88, 1.0), 0, 4)
	_wrap(row, j.goal, Vector2(r.position.x + 80, r.position.y + 58 + dy), 640, 17)
	var tag: String = "GOLD!" if j.gold else ("DONE" if j.done else ("TO DO" if ux else "NOT DONE"))
	HD.text(row, font, Vector2(r.end.x - 20, r.position.y + (U495.v(44, 34) if j.best == "" else 34.0)), tag, 24, col if j.done else Color(0.75, 0.8, 0.88), 2, 6)
	if j.best != "": HD.text(row, font, Vector2(r.end.x - 20, r.position.y + 60), j.best, 18, Color.WHITE, 2, 5)
	HD.text(row, body, Vector2(r.end.x - 20, r.position.y + (U495.v(68, 82) if j.best == "" else 82.0)), j.target, 13, Color(0.8, 0.88, 1.0), 2, 4)

func _wrap(ci: CanvasItem, s: String, pos: Vector2, width: float, size: int) -> void:
	width = preload("res://scripts/level/a11y496/a11y496.gd").tidy(body, s, width, size)   # a11y496
	ci.draw_multiline_string_outline(body, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, 2, HD.capped_outline(size, 4), HD.INK)
	ci.draw_multiline_string(body, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, 2, Color(0.9, 0.96, 1.0))

## the bot file, with teach27's extra sentences on the tips the new rules change
func _bot_rows() -> Array:
	var out := []
	for b in BOTS:
		# foes41: a type this level doesn't field gets no locked "? ? ?" row (it shows once met, on a later level)
		if b[0] != "crane" and not bot_seen(b[0]) and not Roster.allowed(b[0]): continue
		var r: Array = b.duplicate(); r[3] = T27.bot_tip(b[0], b[3]); out.append(r)
	return out

static func bot_seen(key: String) -> bool:
	return Game.data.collected.get("seen:" + key, false)

## twice a second: any bot within 35 m of Vesk counts as met (remembered in the save)
func _note_bots() -> void:
	if state != "" or Game.player == null or not is_instance_valid(Game.player): return
	var pp: Vector3 = Game.player.global_position
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not (b is Node3D) or (b as Node3D).global_position.distance_to(pp) > 35.0: continue
		var k := ""
		if b.has_method("kind"):
			k = b.kind()
			if k == "roller" and b.get("plated") == true: k = "plated"
			elif k == "crew_roller": k = "crew"
		elif b.is_in_group("boss"): k = "crane"
		if k == "" or bot_seen(k): continue
		Game.data.collected["seen:" + k] = true
		if Game.hud and Game.hud.has_method("toast_small"):
			var nm := ""
			for row in BOTS: if row[0] == k: nm = row[1]
			var msg := ("BOT FILE + %s (PAUSE MENU)" % nm) if ux and nm != "" else "BOT FILE: TIPS ADDED (PAUSE MENU)"
			if O237.on() and Teach.hard_fight():   # open237: mid story fight, the note waits for a calm moment
				Teach.request("botfile:" + k, func(): F290.botfile_tick(); Game.hud.toast_small(msg, CYAN), { prio = 3, ttl = 600.0, dur = 2.5, talk_ok = true, persist = false })
			else: F290.botfile_tick(); Game.hud.toast_small(msg, CYAN)

func _moves_test() -> void:
	open_pause(); _open_moves()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var n1 := moves_list.get_child_count()
	_moves_show("bots")
	for i in 3:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var met := BOTS.filter(func(b): return bot_seen(b[0])).size()
	var seen := BOTS.filter(func(b): return bot_seen(b[0])).map(func(b): return b[0])
	var nb := moves_list.get_child_count()
	var nj := 0
	if moves_tabs.size() > 2:
		_moves_show("jobs")
		for i in 3:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		nj = moves_list.get_child_count()
	for a in OS.get_cmdline_user_args():   # (screenshots) --moves-tab=<moves|bots|jobs>, --moves-scroll=<px>
		if a.begins_with("--moves-tab="): _moves_show(a.substr(12)); await get_tree().process_frame
		if a.begins_with("--moves-scroll="): moves_scroll.scroll_vertical = int(a.substr(15))
	print("[menus] moves page: %d moves, %d bots (%d met: %s), %d side jobs, device %d, rows drawn %d, state %s" % [n1, nb, met, ", ".join(seen), nj, moves_dev, _rows_drawn, state])
	if DisplayServer.get_name() == "headless": get_tree().quit()

# ---------------------------------------------------------------- checkpoints + "where am I"
## a checkpoint Vesk touched: remember it (and the way he faced) so Continue and a knockout land there
func _on_checkpoint(p: Vector3) -> void:
	Game.data["checkpoint_pos"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	if Game.cam and "yaw" in Game.cam: Game.data["checkpoint_yaw"] = snappedf(float(Game.cam.yaw), 0.001)
	Game.save()

## a save with progress but no checkpoint spot (older saves): the checkpoint nearest the next story zone
func _fallback_checkpoint() -> Variant:
	if Game.level == null or not ("zones" in Game.level) or not ("checkpoints" in Game.level): return null
	var next: Dictionary = {}
	var any_done := false
	for z in Game.level.zones:
		if Game.is_complete(z.id): any_done = true; continue
		if z.get("kind", "") == "setpiece": continue
		next = z; break
	if not any_done or next.is_empty() or not (next.get("rect") is Rect2): return null
	var c: Vector2 = (next.rect as Rect2).get_center()
	var best = null
	var bd := INF
	for cp in Game.level.checkpoints:
		var d := Vector2(cp.pos.x, cp.pos.z).distance_to(c)
		if d < bd: bd = d; best = cp.pos
	return best

## the optional one-time finds the area polish scripts remember in the save (Game.data.collected keys), per area.
## islands: Game.level.islands names in the area; zones: story zone ids (fallback when Vesk is between islands);
## src: the area file whose finds_on() says the finds are built at all
const FIND_AREAS := [
	{ name = "THE JUNKYARD", islands = ["junkyard", "junk_halt"], zones = ["junk_crash", "junkyard", "dodger_launch"],
		keys = ["junk:lucky_clank", "junk:tram_roof"], src = "res://scripts/level/areas/w_junk_opening.gd",
		more = ["junk:crash_board"], more_src = "res://scripts/level/areas/x_sky_polish.gd" },
	{ name = "DOCK PLAZA", islands = ["plaza", "plaza_park"], zones = ["plaza", "sp_drum"],
		keys = ["plaza:busker", "plaza:lookout"], src = "res://scripts/level/areas/w_plaza_polish.gd" },
	{ name = "CARGO DOCKS", islands = ["pier_a", "pier_b", "pier_c", "pier_d", "depot", "berth"], zones = ["docks", "turbines", "sp_lift"],
		keys = ["docks:scale", "docks:shelf"], src = "res://scripts/level/areas/w_plaza_polish.gd",
		more = ["docks:cards"], more_src = "res://scripts/level/areas/x_sky_polish.gd" },
	{ name = "MARKET TERRACE", islands = ["terrace", "tier2", "tier3", "tier4"], zones = ["terrace"],
		keys = ["terrace:steamer", "terrace:pepper"], src = "res://scripts/level/areas/w_terrace_polish.gd" },
	{ name = "ROOF GARDENS", islands = ["gardens", "promenade", "conservatory", "hive_grove"], zones = ["gardens"],
		keys = ["gardens:topiary", "gardens:koi"], src = "res://scripts/level/areas/w_terrace_polish.gd" },
	{ name = "SIGNAL MAST", islands = ["gallery", "mast_landing", "dish_deck", "mast_cable_station", "mast_terminal"], zones = ["mast_climb", "mast_pylon", "mast"],
		keys = ["pylon:phone", "pylon:perch"], src = "res://scripts/level/areas/w_yard_polish.gd",
		more = ["mast:radio"], more_src = "res://scripts/level/areas/x_sky_polish.gd" },
	{ name = "CRANE YARD", islands = ["yard_gate", "yard_row", "yard_pen", "arena", "yard_foundry", "causeway", "causeway_2"], zones = ["yard_gate", "yard_row", "yard"],
		keys = ["yard:clock", "yard:unit42", "yard:suggest"], src = "res://scripts/level/areas/w_yard_polish.gd" },
]
var _finds_on := {}
var _last_island := ""

static func _found(key: String, col = null) -> bool:
	if col == null: col = Game.data.get("collected")
	return col is Dictionary and bool(col.get(key, false))

func _area_finds_on(a: Dictionary) -> bool:
	if not _finds_on.has(a.src):
		var sc = load(a.src) if ResourceLoader.exists(a.src) else null
		_finds_on[a.src] = sc != null and sc.has_method("finds_on") and sc.finds_on()
	return _finds_on[a.src]

## which FIND_AREAS entry a spot is in (-1: none): the island under it, else the story zone in progress
func _area_at(p: Vector3) -> int:
	var isl := ""
	if Game.level and "islands" in Game.level:
		var best := 7.0
		var hs: Dictionary = Game.level.get("heights") if Game.level.get("heights") is Dictionary else {}
		for n in Game.level.islands:
			if not (Game.level.islands[n] as Rect2).has_point(Vector2(p.x, p.z)): continue
			var dy := absf(p.y - float(hs.get(n, p.y)))
			if dy < best: best = dy; isl = n
	# (the routes and side islands are named after their area: junk_works, pier_barge, mast_pylon, yard_bg_12 ...)
	if isl.begins_with("yard_"): isl = "yard_row" if not isl in ["yard_gate", "yard_pen", "yard_foundry"] else isl
	elif isl.begins_with("junk_"): isl = "junk_halt"
	elif isl.begins_with("pier_"): isl = "pier_a"
	elif isl.begins_with("mast_"): isl = "mast_landing"
	_last_island = isl
	for i in FIND_AREAS.size(): if (FIND_AREAS[i].islands as Array).has(isl): return i
	# between islands (a route, a cable, a rooftop): the area whose island is nearest, if one is close
	if Game.level and "islands" in Game.level:
		var bi := -1
		var bd := 26.0
		for i in FIND_AREAS.size():
			for n in FIND_AREAS[i].islands:
				if not Game.level.islands.has(n): continue
				var r: Rect2 = Game.level.islands[n]
				var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
				var d := q.distance_to(Vector2(p.x, p.z))
				if d < bd: bd = d; bi = i
		if bi >= 0: return bi
	var zid: String = Game.story.current_id() if Game.story and Game.story.has_method("current_id") else ""
	for i in FIND_AREAS.size(): if (FIND_AREAS[i].zones as Array).has(zid): return i
	return -1

## [found, total] in one area (or every area with -1); areas whose finds are switched off don't count
func _finds(i: int, col = null) -> Vector2i:
	var f := 0; var n := 0
	for j in FIND_AREAS.size():
		if i >= 0 and j != i: continue
		var a: Dictionary = FIND_AREAS[j]
		var ks: Array = []
		if _area_finds_on(a): ks.append_array(a.keys)
		# finds a later polish pass added to the same area (x_sky_polish.gd), with their own off switch
		if a.has("more") and _area_finds_on({ src = a.more_src }): ks.append_array(a.more)
		for k in ks:
			n += 1
			if _found(k, col): f += 1
	return Vector2i(f, n)

## the pause card's "where am I" line: e.g. "DOCK PLAZA", "FINDS HERE 1/2", "ALL FINDS 5/18"
func _where_line() -> Array:
	var i := _area_at(Game.player.global_position) if Game.player else -1
	var all := _finds(-1)
	var here := _finds(i) if i >= 0 else Vector2i.ZERO
	return [FIND_AREAS[i].name if i >= 0 else "SKYHARBOR", ("FINDS HERE %d/%d" % [here.x, here.y]) if here.y > 0 else "", ("ALL FINDS %d/%d" % [all.x, all.y]) if all.y > 0 else ""]

# ---------------------------------------------------------------- level progress (ux39)
## how much a card `base` big scales up to fill a touch screen of virtual size `vs` (1 on keys / pad screens,
## and never more than 1.4): at 844x390 the pause card grows x1.35 and the progress page x1.22
func fit_scale(base: Vector2, vs := Vector2.ZERO) -> float:
	if vs == Vector2.ZERO: vs = get_viewport().get_visible_rect().size
	return clampf(minf(vs.x * 0.96 / base.x, vs.y * 0.97 / base.y), 1.0, 1.4)

## scales a centred card up on touch screens (ux39); returns the scale
func _fit(base: Vector2, c: Control = null) -> float:
	var sc := fit_scale(base) if P39.on and preload("res://scripts/device.gd").touch() else 1.0
	if c:
		c.pivot_offset = base * 0.5
		c.scale = Vector2.ONE * sc
	return sc

## what progress39.rows() needs from the menus: the finds (FIND_AREAS) in all and where Vesk is
func progress_ctx() -> Dictionary:
	return { finds = func(): return _finds(-1),
		here = func():
			var i := _area_at(Game.player.global_position) if Game.player else -1
			return [FIND_AREAS[i].name, _finds(i)] if i >= 0 else [] }

func _build_progress() -> void:
	progress_root = Control.new(); _full(progress_root); progress_root.visible = false; layer.add_child(progress_root)
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.02, 0.05, 0.7); _full(dim); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_root.add_child(dim)
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", _panel_box())
	_center(card, PROGRESS_SIZE); progress_root.add_child(card); progress_card = card
	card.draw.connect(_draw_card.bind(card))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); card.add_child(v)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 12); v.add_child(top)
	progress_head = Control.new(); progress_head.custom_minimum_size = Vector2(800, 62)
	progress_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL; progress_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_head.draw.connect(_draw_progress_head)
	top.add_child(progress_head)
	var back := _button("BACK", _close_progress, "home"); back.custom_minimum_size = Vector2(240, 62); top.add_child(back)
	progress_scroll = ScrollContainer.new(); progress_scroll.custom_minimum_size = Vector2(1090, 5 * P39.ROW_H + 4 * 8)
	progress_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	progress_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(progress_scroll)
	U495.bar(progress_scroll, CYAN, GOLD)
	progress_list = VBoxContainer.new(); progress_list.add_theme_constant_override("separation", 8)
	progress_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_scroll.add_child(progress_list)
	progress_hint = _label(20, Color(0.8, 0.88, 0.95, 0.85), false)
	progress_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(progress_hint)

func _draw_progress_head() -> void:
	var ci := progress_head
	var d := P39.level_def()
	var nm := str(d.get("name", "SKYHARBOR"))
	HD.badge(ci, Vector2(30, 31), 24, GOLD)
	HD.icon(ci, "washer", Vector2(30, 31), 15, GOLD, 1.0, 0.0)
	var w := HD.text(ci, font, Vector2(68, U495.v(44, 40)), preload("res://scripts/level/text495/text495.gd").v("EPISODE %d  ·  %s", "LEVEL %d  ·  %s") % [int(d.get("num", 1)), nm], 38, Color(1, 0.86, 0.45), 0, 8)
	HD.text(ci, body, Vector2(U495.v(88, 76) + w, U495.v(42, 40)), preload("res://scripts/level/text495/text495.gd").v("What's here, what waits for later", "What's here, and what waits for later"), 20, Color(0.85, 0.92, 1.0), 0, 4)

func _open_progress() -> void:
	if state != "pause": return
	state = "progress"
	pause_root.visible = false
	progress_root.visible = true
	_fit(PROGRESS_SIZE, progress_card)
	_progress_fill()
	(progress_head.get_parent().get_child(1) as Button).grab_focus()
	Snd.play("ui_select", -6)

func _close_progress() -> void:
	if state != "progress": return
	progress_root.visible = false
	state = "pause"; pause_root.visible = true; progress_btn.grab_focus()
	Snd.play("ui_back", -6)

func _progress_fill() -> void:
	progress_hint.text = _hint("Up / down or mouse wheel: scroll    Esc: back", "Up / down: scroll    {ui_cancel}: back", "Drag to scroll    BACK to return")
	for c in progress_list.get_children(): progress_list.remove_child(c); c.queue_free()
	for r in preload("res://scripts/level/roam495/roam495.gd").rows() + P39.rows(progress_ctx()):   # roam495: what each area still holds, in free roam
		var row := Control.new(); row.custom_minimum_size = Vector2(1080, P39.ROW_H)
		row.mouse_filter = Control.MOUSE_FILTER_PASS   # drags fall through to the scroll (touch)
		row.set_meta("title", r.title)
		row.draw.connect(func(): row.set_meta("fits", P39.draw_row(row, row.size, r, font, body, ui_t)))
		progress_list.add_child(row)
	progress_scroll.scroll_vertical = 0

func _progress_input(e: InputEvent) -> bool:
	if e.is_action_pressed("ui_down"): progress_scroll.scroll_vertical += 96; return true
	if e.is_action_pressed("ui_up"): progress_scroll.scroll_vertical -= 96; return true
	return false

# ---------------------------------------------------------------- device-aware hints (UX pass)
func _touch() -> bool:
	return ui_dev == 2

## keys, pad or touch: from the last real input (emulated mouse from a touch never counts as the keyboard)
func _track_device(e: InputEvent) -> void:
	var d := ui_dev
	if e is InputEventScreenTouch or e is InputEventScreenDrag: d = 2
	elif preload("res://scripts/level/pad498/pad498.gd").ON and ui_dev != 2: preload("res://scripts/level/pad498/pad498.gd").feed(e); return   # pad498: one answer to what is in hand
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5): d = 1
	elif e is InputEventKey or (e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION): d = 0
	if d != ui_dev:
		ui_dev = d
		_refresh_hints()

func _hint(kb: String, pad: String, touch: String) -> String:
	return preload("res://scripts/level/pad498/pad498.gd").keep(([kb, Pad.fill(pad), touch][ui_dev]) if ux else kb, _hint.bind(kb, pad, touch))   # pad498: a line on screen is worded again

func _refresh_hints() -> void:
	if title_hint: title_hint.text = _hint("Arrows / W S to choose    Enter to select", "D-pad / stick to choose    {ui_accept} to select    {ui_cancel} to go back", "Tap a button to pick it")
	if settings_keys and not tab_ids.is_empty(): settings_keys.text = _hint("Up / down to choose    Left / right to change\nQ / E to switch tabs    Esc to go back",
		"Up / down to choose    Left / right to change\n{lb} / {rb} to switch tabs    {ui_cancel} to go back",
		"Tap a value to change it (its left end steps back)\nTap a tab to switch    BACK when done")
	elif settings_keys: settings_keys.text = _hint("Up / down to choose    Left / right to change    Esc to go back",
		"Up / down to choose    Left / right to change    {ui_cancel} to go back",
		"Tap a value to change it (its left end steps back)    Drag to scroll    BACK when done")
	if state == "moves": _moves_show(moves_tab)
	if state == "progress": _progress_fill()

## the title's line under the buttons: where Continue picks up, or that there is nothing to continue
func _title_info_text() -> String:
	if not FileAccess.file_exists(Game.SAVE_PATH): return "No saved game yet. NEW GAME starts the story."
	var d = preload("res://scripts/level/save207/save207.gd").read(Game.SAVE_PATH)     # save207: mended like Continue reads it
	if not (d is Dictionary): return ""
	var where := ""
	var cp = d.get("checkpoint_pos")
	if cp is Array and cp.size() == 3:
		var i := _area_at(Vector3(float(cp[0]), float(cp[1]), float(cp[2])))
		if i >= 0: where = FIND_AREAS[i].name
	if where == "" and Game.level and "zones" in Game.level:
		var done: Dictionary = d.get("completed", {}) if d.get("completed") is Dictionary else {}
		for z in Game.level.zones:
			if not done.has("%s:%s" % [d.get("level", "skyharbor"), z.id]) and z.has("name"): where = z.name; break
	var fa := _finds(-1, d.get("collected", {}))
	var parts := []
	if where != "": parts.append(where.capitalize() if where != "THE JUNKYARD" else "The Junkyard")
	parts.append("%s sprockets" % _thousands(int(d.get("nuts", 0))))
	if fa.y > 0: parts.append("finds %d/%d" % [fa.x, fa.y])
	return "Continue from: " + "  ·  ".join(parts)

func _new_game_pressed() -> void:
	if not ux or not FileAccess.file_exists(Game.SAVE_PATH) or new_armed > 0.0:
		_disarm_new(); _start(false); return
	new_armed = 5.0
	new_btn.text = "START OVER?"
	new_btn.set_meta("warn", true)
	if title_info: title_info.text = _hint("This replaces your saved game. Press NEW GAME again to start over.",
		"This replaces your saved game. Press {ui_accept} again to start over.", "This replaces your saved game. Tap again to start over.")
	if title_info: title_info.add_theme_color_override("font_color", Color(1.0, 0.62, 0.45))
	Snd.play("shop_deny", -10)

func _disarm_new() -> void:
	new_armed = 0.0
	if new_btn == null: return
	new_btn.text = "NEW GAME"; new_btn.set_meta("warn", false); new_btn.queue_redraw()
	if title_info:
		title_info.text = _title_info_text()
		title_info.add_theme_color_override("font_color", Color(0.85, 0.93, 1.0, 0.9))

func _continue_test() -> void:
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://continue_test.json"
	var pl: CharacterBody3D = Game.player
	var fails := 0
	var cps: Array = Game.level.checkpoints
	for i in cps.size():
		var c: Vector3 = cps[i].pos
		pl.respawn_pos = Vector3(0, -100, 0); Game.data.erase("checkpoint_pos")     # (so the start checkpoint counts as a new one too)
		pl.global_position = c + Vector3(0, 0.3, 0); pl.velocity = Vector3.ZERO
		for f in 90:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			if Game.data.get("checkpoint_pos") is Array and f > 3: break
		var cp = Game.data.get("checkpoint_pos")
		var saved: bool = cp is Array and Vector3(cp[0], cp[1], cp[2]).distance_to(c) < 0.05
		var file_ok := FileAccess.get_file_as_string(Game.SAVE_PATH).contains("checkpoint_pos")
		# away, then back the way Continue does it
		pl.global_position = c + Vector3(0, 60, 0); pl.velocity = Vector3.ZERO
		_place_at_checkpoint()
		var landed := false
		for f in 120:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			if pl.grounded and pl.global_position.distance_to(c) < 1.5: landed = true; break
		var ai := _area_at(pl.global_position)
		var ok := saved and file_ok and landed
		if not ok: fails += 1
		print("[continue-test] %s cp %d %s  saved=%s landed=%s area %s (island '%s')" % ["PASS" if ok else "FAIL", i, c.snapped(Vector3(0.1, 0.1, 0.1)),
			saved, landed, FIND_AREAS[ai].name if ai >= 0 else "-", _last_island])
	# knocked out away from the checkpoint: back on it, patched up
	var c0: Vector3 = cps[mini(3, cps.size() - 1)].pos
	pl.respawn_pos = c0
	pl.global_position = c0 + Vector3(4, 0.3, 0)
	Game.combat.hull = 1
	Game.player_downed.emit()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.5): return
	var ko_ok: bool = pl.global_position.distance_to(c0) < 1.5 and Game.combat.hull == Game.combat.max_hull and not Game.input_locked
	if not ko_ok: fails += 1
	print("[continue-test] %s knockout: back at %s (cp %s) hull %d/%d" % ["PASS" if ko_ok else "FAIL", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), c0, Game.combat.hull, Game.combat.max_hull])
	# an old save: progress but no checkpoint spot -> the checkpoint nearest the next zone
	Game.data.erase("checkpoint_pos")
	for z in Game.level.zones:
		if z.id == "gardens": break
		Game.data.completed["%s:%s" % [Game.data.level, z.id]] = true
	var fb = _fallback_checkpoint()
	var fb_ok: bool = fb != null and _area_at(fb) >= 0
	if not fb_ok: fails += 1
	print("[continue-test] %s fallback (next zone gardens): %s area %s" % ["PASS" if fb_ok else "FAIL", fb, FIND_AREAS[_area_at(fb)].name if fb_ok else "-"])
	print("[continue-test] where line here: %s; title line: %s" % [_where_line(), _title_info_text()])
	fails += load("res://scripts/level/save207/save207_test.gd").old_save_checks(self)     # save207: old / odd save files mended
	print("[continue-test] %s: %d checkpoints, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", cps.size(), fails])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	get_tree().quit(0 if fails == 0 else 1)

# ---------------------------------------------------------------- tabbed PC settings (pc_settings.gd)
const SLIDER_FMT := { fov = "%d°", brightness = "%d%%" }
var settings_defaults := {}
var row_label := {}             # setting key -> its row title (for the info panel)
var reset_btn: Button

## the values a choice row cycles through ([] for sliders and switches)
func _opts(k: String) -> Array:
	if CHOICES.has(k): return CHOICES[k]
	if not PCS.on(): return []
	if k == "window_size": return PCS.sizes()
	if PCS.CHOICES.has(k): return PCS.CHOICES[k]
	return []

func _idx(k: String) -> int:
	if k == "window_size": return maxi(0, PCS.sizes().find(str(settings.window_size)))
	return int(settings[k])

func _tabs_wanted() -> Array:
	var t: Array = []
	if PCS.pc(): t.append_array([["graphics", "GRAPHICS", "bloom"], ["display", "DISPLAY", "play"]])
	t.append(["audio", "AUDIO", "chat"])
	t.append(["controls", "CONTROLS", "sliders"])
	t.append(["camera", "CAMERA", U495.hero()])
	t.append(["gameplay", "GAMEPLAY", "flag"])
	# (OS.get_cmdline_user_args() --settings-all-tabs shows graphics / display in headless tests too)
	if not PCS.pc() and OS.get_cmdline_user_args().has("--settings-all-tabs"):
		t.push_front(["display", "DISPLAY", "play"]); t.push_front(["graphics", "GRAPHICS", "bloom"])
	return t

func _build_settings_pc() -> void:
	var W := SETTINGS_PC_SIZE
	settings_root = Control.new(); _full(settings_root); settings_root.visible = false; layer.add_child(settings_root)
	var dim := ColorRect.new(); dim.color = Color(0.0, 0.02, 0.05, 0.7); _full(dim); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_root.add_child(dim)
	var card := Control.new(); _center(card, W); settings_root.add_child(card); settings_card = card
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_settings_card.bind(card))
	# tabs (click, Q / E, LB / RB)
	var tabs := _tabs_wanted()
	var tw := 142.0
	var tx := W.x - 74.0 - tabs.size() * (tw + 6.0)
	for i in tabs.size():
		var t: Array = tabs[i]
		var b := Button.new(); b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(tx + i * (tw + 6.0), 24); b.size = Vector2(tw, 56)
		var e := StyleBoxEmpty.new()
		for c in ["normal", "hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(c, e)
		b.set_meta("label", t[1]); b.set_meta("icon", t[2])
		b.draw.connect(_draw_tab.bind(b, t[0]))
		b.mouse_entered.connect(b.queue_redraw); b.mouse_exited.connect(b.queue_redraw)
		b.pressed.connect(func(): _show_tab(t[0]); Snd.play("ui_move", -6, 0.0, 0.05))
		card.add_child(b)
		tab_ids.append(t[0]); tab_btns[t[0]] = b
	# rows
	var scroll := ScrollContainer.new(); scroll.position = Vector2(40, 112); scroll.size = Vector2(812, 574)
	scroll.follow_focus = true; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll); settings_scroll = scroll
	var vb := scroll.get_v_scroll_bar(); vb.custom_minimum_size.x = 14
	var trk := StyleBoxFlat.new(); trk.bg_color = Color(0.1, 0.18, 0.26, 0.8); trk.set_corner_radius_all(7)
	U495.reserve(trk)
	var grb := StyleBoxFlat.new(); grb.bg_color = Color(CYAN, 0.75); grb.set_corner_radius_all(7)
	var grh := grb.duplicate(); grh.bg_color = GOLD
	vb.add_theme_stylebox_override("scroll", trk)
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]: vb.add_theme_stylebox_override(k, grh if k != "grabber" else grb)
	var holder := VBoxContainer.new(); holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(holder)
	for t in tabs:
		var page := VBoxContainer.new(); page.add_theme_constant_override("separation", 9)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL; page.visible = false
		var pad := MarginContainer.new(); pad.add_theme_constant_override("margin_left", 14); pad.add_theme_constant_override("margin_top", 8)
		pad.add_theme_constant_override("margin_bottom", 8); pad.add_theme_constant_override("margin_right", int(U495.v(14, 10)))
		pad.add_child(page); holder.add_child(pad); pad.visible = false
		tab_pages[t[0]] = page
		_fill_tab(t[0], page)
	# info panel
	info_art = Control.new(); info_art.position = Vector2(872, 112); info_art.size = Vector2(W.x - 872 - 40, 574)
	info_art.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(info_art)
	info_art.draw.connect(_draw_info)
	# footer
	var back := _button("BACK", _close_settings, "home"); back.position = Vector2(34, 704)
	back.custom_minimum_size = Vector2(270, 60); card.add_child(back)
	back.set_deferred("size", Vector2(270, 60))   # hud202: the 400 px default minimum is only dropped on the next frame, so a size set now stayed 400 wide (BACK ran under RESET TAB)
	reset_btn = _button("RESET TAB", _reset_tab, "restart"); reset_btn.position = Vector2(U495.v(300, 326), 704)
	reset_btn.custom_minimum_size = Vector2(310, 60); card.add_child(reset_btn)
	reset_btn.set_deferred("size", Vector2(310, 60))
	var sh := _label(16, Color(0.8, 0.88, 0.95, 0.75), false)
	sh.position = Vector2(860, 708); sh.size = Vector2(W.x - 860 - 46, 56); sh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sh.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; sh.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(sh); settings_keys = sh
	sh.text = "Up / down to choose    Left / right to change\nQ / E to switch tabs    Esc to go back"
	# frame-rate readout (DISPLAY > SHOW FPS)
	fps_label = _label(15, Color(0.75, 1.0, 0.6), true); fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.anchor_left = 1.0; fps_label.anchor_right = 1.0; fps_label.offset_left = -260; fps_label.offset_right = -10
	fps_label.offset_top = 2; fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; fps_label.visible = false
	layer.add_child(fps_label)

func _fill_tab(id: String, p: VBoxContainer) -> void:
	match id:
		"graphics":
			_choice_row(p, "gfx_preset", "QUALITY PRESET")
			_section(p, "DETAIL")
			_choice_row(p, "shadows", "SHADOWS")
			_choice_row(p, "aa", "ANTI-ALIASING")
			_choice_row(p, "render_scale", "RENDER SCALE")
			_choice_row(p, "upscaler", "UPSCALER")
			_choice_row(p, "gi", "GLOBAL ILLUMINATION")
			_choice_row(p, "ao", "AMBIENT OCCLUSION")
			_choice_row(p, "vfog", "VOLUMETRIC FOG")
			_choice_row(p, "ssr", "REFLECTIONS")
			_choice_row(p, "bloom", "BLOOM")
			_choice_row(p, "aniso", "TEXTURE FILTERING")
			_choice_row(p, "lod", "LEVEL OF DETAIL")
		"display":
			_choice_row(p, "window_mode", "WINDOW MODE")
			_choice_row(p, "window_size", "WINDOW SIZE")
			_choice_row(p, "vsync", "VSYNC")
			_choice_row(p, "fps_cap", "FRAME RATE LIMIT")
			_slider_row(p, "brightness", "BRIGHTNESS", 50, 150)
			_toggle_row(p, "show_fps", "SHOW FPS")
		"audio":
			_slider_row(p, "master", "MASTER VOLUME", 0, 100)
			_slider_row(p, "music", "MUSIC VOLUME", 0, 100)
			_slider_row(p, "sfx", "EFFECTS VOLUME", 0, 100)
			_slider_row(p, "voice", "VOICE VOLUME", 0, 100)
			_toggle_row(p, "bg_audio", "AUDIO IN BACKGROUND")
		"controls":
			_section(p, "LOOK")
			_slider_row(p, "look", "MOUSE SENSITIVITY", 20, 250)
			_slider_row(p, "pad_look", "STICK SENSITIVITY", 20, 250)
			_toggle_row(p, "invert_x", "INVERT LOOK X")
			_toggle_row(p, "invert_y", "INVERT LOOK Y")
			_choice_row(p, "aim_assist", "AIM ASSIST")
			_section(p, "CONTROLLER")
			_choice_row(p, "pad_icons", "BUTTON ICONS")
			_toggle_row(p, "vibration", "VIBRATION")
			_slider_row(p, "pad_deadzone", "STICK DEAD ZONE", 5, 40)
			if not preload("res://scripts/device.gd").touch() or OS.get_cmdline_user_args().has("--settings-all-tabs"):
				_section(p, "KEY BINDINGS")
				var hh := HBoxContainer.new(); hh.add_theme_constant_override("separation", 12); p.add_child(hh)
				for c in [["ACTION", 290], ["PRIMARY", 150], ["SECONDARY", 150], ["CONTROLLER", 130]]:
					var l := _label(15, Color(0.75, 0.88, 1.0, 0.7)); l.text = c[0]; l.custom_minimum_size = Vector2(c[1], 0)
					if c[0] != "ACTION": l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					hh.add_child(l)
				for b in PCS.BINDS: _bind_row(p, b[0], b[1])
		"camera":
			_slider_row(p, "fov", "FIELD OF VIEW", 50, 80, 1)
			_choice_row(p, "cam_dist", "CAMERA DISTANCE")
			_toggle_row(p, "recenter", "AUTO-CENTER CAMERA")
			_choice_row(p, "shake", "SCREEN SHAKE")
		"gameplay":
			_choice_row(p, "difficulty", "DIFFICULTY")
			_section(p, "ACCESSIBILITY")
			_toggle_row(p, "subtitles", "SUBTITLES")
			_choice_row(p, "sub_size", "TEXT SIZE" if A497.ON and not preload("res://scripts/device.gd").touch() else "SUBTITLE SIZE")
			_choice_row(p, "sub_bg", "SUBTITLE BACKING")
			_choice_row(p, "hitstop", "HIT-STOP / SLOW-MO")
			_choice_row(p, "flashing", "FLASHING LIGHTS")
			if preload("res://scripts/level/a11y495/a11y495_hold.gd").rows():   # a11y495
				_section(p, "HOLD OR TOGGLE")
				_choice_row(p, "hold_fire", "FIRE")
				_choice_row(p, "hold_aim", "AIM / STRAFE")
				_choice_row(p, "hold_wheel", "WEAPON WHEEL")
				_choice_row(p, "hold_jump", "JUMP / GLIDE")
	for k in setting_rows:
		if row_tab.has(k): continue
		row_tab[k] = id
		var ctl: Control = setting_rows[k].ctl
		var h := ctl.get_parent() as HBoxContainer
		row_label[k] = (h.get_child(0) as Label).text
		_hot(h)
		if not tab_first.has(id): tab_first[id] = ctl
	for k in bind_btns:
		var row: String = k.get_slice(":", 0)
		if not row_tab.has("bind:" + row):
			row_tab["bind:" + row] = id
			if not tab_first.has(id): tab_first[id] = bind_btns[k]

## a row lights up behind while one of its controls has the focus
func _hot(h: Control) -> void:
	h.draw.connect(func():
		var fo := h.get_viewport().gui_get_focus_owner() if h.is_inside_tree() else null
		if fo and h.is_ancestor_of(fo):
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(1.0, 0.75, 0.3, 0.08); sb.border_color = Color(GOLD, 0.35)
			sb.set_border_width_all(0); sb.border_width_left = 4; sb.set_corner_radius_all(8)
			h.draw_style_box(sb, Rect2(Vector2(-10, -3), h.size + Vector2(14, 6))))

func _show_tab(id: String, focus_first := true) -> void:
	if not id in tab_ids: return
	listening = {}
	tab_cur = id; tab_last = id
	for t in tab_ids:
		(tab_pages[t] as Control).visible = t == id
		(tab_pages[t] as Control).get_parent().visible = t == id
		(tab_btns[t] as Button).queue_redraw()
	settings_scroll.scroll_vertical = 0
	if focus_first and tab_first.has(id): (tab_first[id] as Control).grab_focus()
	info_note = ""
	if info_art: info_art.queue_redraw()

func _tab_input(e: InputEvent) -> bool:
	var d := 0
	if e is InputEventKey and e.pressed:
		var pk := (e as InputEventKey).physical_keycode
		if pk == KEY_Q: d = -1
		elif pk == KEY_E: d = 1
	elif e is InputEventJoypadButton and e.pressed:
		var bi := (e as InputEventJoypadButton).button_index
		if bi == JOY_BUTTON_LEFT_SHOULDER: d = -1
		elif bi == JOY_BUTTON_RIGHT_SHOULDER: d = 1
	if d == 0: return false
	_show_tab(tab_ids[posmod(tab_ids.find(tab_cur) + d, tab_ids.size())])
	Snd.play("ui_move", -6, 0.0, 0.05)
	return true

func _info_for(k: String) -> void:
	info_key = k; info_note = ""
	if info_art: info_art.queue_redraw()
	if tab_pages.has(tab_cur):
		for c in (tab_pages[tab_cur] as Control).get_children(): (c as CanvasItem).queue_redraw()

func _reset_tab() -> void:
	for k in row_tab:
		if row_tab[k] != tab_cur or not settings_defaults.has(k): continue
		settings[k] = settings_defaults[k]
	if tab_cur == "controls": PCS.reset_keys(); Pad.reset(); _sync_binds()
	if tab_cur == "graphics": settings.gfx_preset = PCS.match_preset(settings)
	if tab_cur == "display": PCS.apply_display(settings)
	_sync_rows(); _apply_settings()
	info_note = "%s set back to its defaults." % (tab_btns[tab_cur] as Button).get_meta("label")
	Snd.play("ui_select", -6)

## the header: badge, title, the Q / E (LB / RB) caps either side of the tabs, a rule under them
func _draw_settings_card(c: Control) -> void:
	HD.panel(c, Rect2(Vector2(6, 6), c.size - Vector2(12, 12)), CYAN, 22)
	var bc := Vector2(66, 54)
	HD.badge(c, bc, 26, GOLD)
	HD.icon(c, "sliders", bc, 15, GOLD.lightened(0.2))
	HD.text(c, font, Vector2(102, 68), "SETTINGS", 34, Color(1, 0.8, 0.35), 0, 8)
	if tab_ids.size() > 1:
		var b0 := tab_btns[tab_ids[0]] as Button
		var b1 := tab_btns[tab_ids[-1]] as Button
		var pad := ui_dev == 1
		if ui_dev != 2:
			HD.keycap(c, Vector2(b0.position.x - 26, 52), "LB" if pad else "Q", pad)
			HD.keycap(c, Vector2(b1.position.x + b1.size.x + 26, 52), "RB" if pad else "E", pad)
	c.draw_line(Vector2(34, 96), Vector2(c.size.x - 34, 96), Color(CYAN, 0.35), 2.0)
	c.draw_line(Vector2(34, 694), Vector2(c.size.x - 34, 694), Color(CYAN, 0.25), 2.0)

func _draw_tab(b: Button, id: String) -> void:
	var cur := id == tab_cur
	var hov := b.is_hovered()
	var r := Rect2(Vector2(3, 4), b.size - Vector2(6, 8))
	var acc := GOLD if cur else CYAN
	HD.panel(b, r, acc, 10, 0.1, 1.0 if cur or hov else 0.6,
		HD.PANEL_TOP.lerp(Color(0.6, 0.4, 0.1, 0.97), 1.0 if cur else 0.0), HD.PANEL_BOT.lerp(Color(0.3, 0.17, 0.03, 0.97), 1.0 if cur else 0.0))
	var cy := r.get_center().y
	HD.icon(b, str(b.get_meta("icon")), Vector2(r.position.x + 22, cy), 9, acc.lightened(0.2), 1.0 if cur else 0.75)
	HD.text(b, font, Vector2(r.position.x + 38, cy + 7), str(b.get_meta("label")), 18, Color(1, 0.95, 0.8) if cur else Color(0.8, 0.9, 1.0, 0.85), 0, 5)
	if cur: b.draw_rect(Rect2(r.position.x + 18, r.end.y + 1, r.size.x - 36, 3), GOLD)

## the right-hand panel: what the focused option does, what it costs, and a little about this PC
func _draw_info() -> void:
	var ci := info_art
	var r := Rect2(Vector2.ZERO, ci.size)
	HD.panel(ci, r, CYAN, 18, 0.0, 0.95)
	var x0 := 26.0
	var w := r.size.x - 52.0
	var k := info_key
	var title := ""
	var desc := ""
	var cost := ""
	if not listening.is_empty() and int(listening.slot) == 2:
		title = "PRESS A BUTTON"
		desc = "Press the controller button or trigger for %s.\n\nOptions or Esc cancels.  Backspace clears this slot." % PCS._row(listening.row)[1]
	elif not listening.is_empty():
		title = "PRESS A KEY"
		desc = "Press the key or mouse button for %s.\n\nBackspace clears this slot.  Esc cancels." % PCS._row(listening.row)[1]
	elif k.begins_with("bind:"):
		var row := PCS._row(k.substr(5))
		title = row[1]
		desc = "Click a slot or press Enter (or %s) on it, then press the new key, mouse button or controller button. A key another action already uses swaps over to it.\n\nController: %s" % [Pad.fill("{ui_accept}"), PCS.PAD.get(k.substr(5), "-") if Pad.old() else (Pad.word(Pad.code(k.substr(5))) if Pad.defaults().has(k.substr(5)) else "LEFT STICK")]
	elif k != "":
		title = row_label.get(k, k)
		var inf: Array = PCS.INFO.get(k, ["", ""])
		if k == "sub_size" and A497.ON: inf = ["The size of subtitles, messages, the objective and the rest of the on-screen display.", ""]   # a11y497
		desc = inf[0]; cost = inf[1]
		if CHOICE_HINTS.has(k): desc = (desc + "\n\n" if desc != "" else "") + _opts(k)[int(settings[k])] + ": " + CHOICE_HINTS[k][int(settings[k])]
	HD.text(ci, font, Vector2(x0, 50), title, 26, GOLD, 0, 6)
	ci.draw_line(Vector2(x0, 66), Vector2(r.end.x - 26, 66), Color(CYAN, 0.35), 2.0)
	var y := 98.0
	if desc != "":
		var dw: float = preload("res://scripts/level/a11y496/a11y496.gd").tidy(body, desc, w, 19)   # a11y496
		ci.draw_multiline_string_outline(body, Vector2(x0, y), desc, HORIZONTAL_ALIGNMENT_LEFT, dw, 19, -1, 4, HD.INK)
		ci.draw_multiline_string(body, Vector2(x0, y), desc, HORIZONTAL_ALIGNMENT_LEFT, dw, 19, -1, Color(0.9, 0.96, 1.0))
		var lines := body.get_multiline_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, dw, 19).y
		y += lines + 16
	if cost != "":
		var cc := { "LOW": Color(0.55, 1.0, 0.55), "MEDIUM": GOLD, "HIGH": Color(1.0, 0.5, 0.35), "VARIES": CYAN }.get(cost, CYAN) as Color
		var lw := HD.text(ci, font, Vector2(x0, y + 8), "PERFORMANCE COST", 16, Color(0.8, 0.88, 1.0, 0.8), 0, 4)
		var pr := Rect2(x0 + lw + 14, y - 12, font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26, 28)
		HD.panel(ci, pr, cc, 14, 0.0)
		HD.text(ci, font, Vector2(pr.get_center().x, y + 8), cost, 17, cc.lightened(0.3), 1, 4)
		y += 44
	if k == "gfx_preset":
		# what the preset sets, row by row
		for rk in PCS.PRESET_ROWS:
			HD.text(ci, body, Vector2(x0 + 6, y), row_label.get(rk, rk), 15, Color(0.8, 0.88, 1.0, 0.85), 0, 3)
			HD.text(ci, font, Vector2(r.end.x - 30, y), _opts(rk)[int(settings[rk])], 15, Color(1, 0.9, 0.6), 2, 3)
			y += 21
	if info_note != "":
		ci.draw_multiline_string(body, Vector2(x0, maxf(y + 8, r.end.y - 170)), info_note, HORIZONTAL_ALIGNMENT_LEFT, w, 17, -1, Color(0.55, 1.0, 0.55))
	# this PC (graphics / display tabs)
	var by := r.end.y - 118
	if tab_cur in ["graphics", "display"] and y < by - 6:
		var br := Rect2(18, by, r.size.x - 36, 100)
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.07, 0.13, 0.65); sb.set_corner_radius_all(10)
		ci.draw_style_box(sb, br)
		if _gpu_name == "": _gpu_name = RenderingServer.get_video_adapter_name()   # once: each call waits on the render thread
		var gpu := _gpu_name
		if gpu == "": gpu = "Unknown graphics card"
		var vs := get_viewport().get_visible_rect().size
		var ws := DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i(vs)
		var sc: float = PCS.SCALES[int(settings.render_scale)]
		HD.text(ci, font, Vector2(br.position.x + 16, by + 26), "THIS PC", 15, CYAN, 0, 4)
		HD.text(ci, font, Vector2(br.end.x - 16, by + 26), "%d FPS" % Engine.get_frames_per_second(), 15, Color(0.6, 1.0, 0.55), 2, 4)
		HD.text(ci, body, Vector2(br.position.x + 16, by + 52), gpu.left(40), 15, Color(0.88, 0.95, 1.0), 0, 3)
		HD.text(ci, body, Vector2(br.position.x + 16, by + 78), "Window %dx%d  ·  3D drawn at %dx%d" % [ws.x, ws.y, int(ws.x * sc), int(ws.y * sc)], 15, Color(0.8, 0.88, 1.0, 0.85), 0, 3)

# ---- key binding rows
func _bind_row(parent: Control, row: String, text: String) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); parent.add_child(h)
	var l := _label(20, Color(0.88, 0.95, 1.0)); l.text = text; l.custom_minimum_size = Vector2(290, 0); h.add_child(l)
	for slot in 2:
		var b := Button.new(); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(150, 44)
		var e := StyleBoxEmpty.new()
		for c in ["normal", "hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(c, e)
		b.draw.connect(_draw_bind.bind(b, row, slot))
		b.pressed.connect(func(): listening = { row = row, slot = slot, t = 0.0, at = Time.get_ticks_msec() }; info_key = "bind:" + row; info_note = ""; b.queue_redraw(); Snd.play("ui_select", -8))
		b.focus_entered.connect(func(): _info_for("bind:" + row); b.queue_redraw())
		b.focus_exited.connect(b.queue_redraw)
		b.mouse_entered.connect(func(): b.grab_focus())
		h.add_child(b)
		bind_btns["%s:%d" % [row, slot]] = b
	if Pad.old() or not Pad.defaults().has(row):
		var pl := _label(16, Color(0.75, 0.88, 1.0, 0.75)); pl.text = PCS.PAD.get(row, "-") if Pad.old() else "L-STICK"; pl.custom_minimum_size = Vector2(130, 0)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(pl)
	else:
		# pad48: the controller button, rebindable like the keys (slot 2)
		var b := Button.new(); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(130, 44)
		var e := StyleBoxEmpty.new()
		for c in ["normal", "hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(c, e)
		b.draw.connect(_draw_bind.bind(b, row, 2))
		b.pressed.connect(func(): listening = { row = row, slot = 2, t = 0.0, at = Time.get_ticks_msec() }; info_key = "bind:" + row; info_note = ""; b.queue_redraw(); Snd.play("ui_select", -8))
		b.focus_entered.connect(func(): _info_for("bind:" + row); b.queue_redraw())
		b.focus_exited.connect(b.queue_redraw)
		b.mouse_entered.connect(func(): b.grab_focus())
		h.add_child(b)
		bind_btns["%s:2" % row] = b
	_hot(h)

func _draw_bind(b: Button, row: String, slot: int) -> void:
	var foc := b.has_focus()
	var live: bool = not listening.is_empty() and listening.row == row and listening.slot == slot
	var r := Rect2(Vector2(4, 3), b.size - Vector2(8, 6))
	var acc := GOLD if foc or live else CYAN
	HD.panel(b, r, acc, 9, 0.0, 1.0)
	if slot == 2:
		var pc := Pad.code(row)
		if live:
			HD.text(b, font, Vector2(r.get_center().x, r.get_center().y + 7), "PRESS", 19, Color(1, 0.85, 0.4, 0.55 + 0.45 * absf(sin(ui_t * 5.0))), 1, 5)
			if not get_tree().process_frame.is_connected(b.queue_redraw): get_tree().process_frame.connect(b.queue_redraw, CONNECT_ONE_SHOT)   # menus206: a deferred redraw from inside draw looped in one flush (message queue out of memory, crash)
		elif pc == "": HD.text(b, font, Vector2(r.get_center().x, r.get_center().y + 7), "-", 19, Color(0.7, 0.8, 0.9, 0.5), 1, 5)
		else: HD.keycap(b, r.get_center(), Pad.token(pc), true)
		return
	var code: String = PCS.slots(row)[slot]
	var txt := PCS.name_of(code) if code != "" else "-"
	var col := Color(1, 0.9, 0.55) if foc else Color(0.9, 0.96, 1.0)
	if code == "": col = Color(0.7, 0.8, 0.9, 0.5)
	if live:
		txt = "PRESS A KEY"
		col = Color(1, 0.85, 0.4, 0.55 + 0.45 * absf(sin(ui_t * 5.0)))
		if not get_tree().process_frame.is_connected(b.queue_redraw): get_tree().process_frame.connect(b.queue_redraw, CONNECT_ONE_SHOT)   # menus206: a deferred redraw from inside draw looped in one flush (message queue out of memory, crash)
	HD.text(b, font, Vector2(r.get_center().x, r.get_center().y + 7), txt, 19, col, 1, 5)

func _sync_binds() -> void:
	for k in bind_btns: (bind_btns[k] as Button).queue_redraw()

func _listen_input(e: InputEvent) -> void:
	# flake277: the 0.15 s guard (it keeps the press that started listening from binding itself) counts wall-clock time.
	# Counted from _process dt it ran slow: paused in a hit-stop or slow-mo, Engine.time_scale stays where it was (Main,
	# which resets it, is paused too), and a long frame's dt can be cut short, so a quick second press was dropped.
	var young: bool = float(listening.t) < 0.15 if _no_f277 else Time.get_ticks_msec() - int(listening.get("at", 0)) < 150
	if young or e.is_echo(): return
	var code := ""
	if e is InputEventKey and e.pressed:
		var pk := (e as InputEventKey).physical_keycode
		if pk == KEY_ESCAPE: _end_listen(""); return
		if pk in [KEY_BACKSPACE, KEY_DELETE]: code = "-"
		else: code = PCS.enc(e)
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		code = PCS.enc(e)
	elif e is InputEventJoypadButton and e.pressed and int(listening.slot) != 2:
		_end_listen(""); return     # a pad button on a keyboard slot cancels
	if int(listening.slot) == 2:
		_listen_pad(e); return
	if code == "": return
	var row: String = listening.row
	var slot: int = listening.slot
	var from := PCS.bind(row, slot, "" if code == "-" else code)
	_end_listen(row)
	if code == "-": info_note = "Slot cleared."
	elif from != "" and from != PCS._row(row)[1]: info_note = "%s was on %s: the two swapped." % [PCS.name_of(code), from]
	else: info_note = "%s set to %s." % [PCS._row(row)[1], PCS.name_of(code)]
	info_note = P497.note(row, "" if code == "-" else code, from, info_note)      # pad497: an action left without a key is named
	_save_settings()

## pad48: waiting for a controller button for a row's CONTROLLER slot. Options / touchpad / Esc cancel,
## Backspace clears; a button another row uses swaps over.
func _listen_pad(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		var pk := (e as InputEventKey).physical_keycode
		if pk == KEY_ESCAPE: _end_listen(""); return
		if pk in [KEY_BACKSPACE, KEY_DELETE]:
			var r0: String = listening.row
			Pad.bind(r0, ""); _end_listen(r0); info_note = "Slot cleared."; _save_settings()
		return
	if e is InputEventJoypadButton and e.pressed and (e as InputEventJoypadButton).button_index in Pad.RESERVED:
		_end_listen(""); return
	var c := Pad.enc(e)
	if c == "" or not e.is_pressed(): return
	var row: String = listening.row
	var from := Pad.bind(row, c)
	_end_listen(row)
	if from != "": info_note = "%s was on %s: the two swapped." % [Pad.word(c), PCS._row(from)[1]]
	else: info_note = "%s set to %s." % [PCS._row(row)[1], Pad.word(c)]
	_save_settings()

func _end_listen(row: String) -> void:
	var b: Button = bind_btns.get("%s:%d" % [listening.get("row", ""), int(listening.get("slot", 0))])
	listening = {}
	_sync_binds()
	if b: b.grab_focus()
	if info_art: info_art.queue_redraw()
	Snd.play("ui_select" if row != "" else "ui_back", -6)

## an on / off row drawn like a choice row (tabbed page): any press, left or right flips it
func _toggle_row(parent: Control, key: String, text: String) -> void:
	var h := _row(parent, text)
	var b := Button.new(); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(300, 48)
	var e := StyleBoxEmpty.new()
	for c in ["normal", "hover", "focus", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(c, e)
	b.draw.connect(func():
		var foc := b.has_focus()
		var on: bool = settings[key]
		var r := Rect2(Vector2(4, 4), b.size - Vector2(8, 8))
		HD.panel(b, r, GOLD if foc else CYAN, 10, 0.0, 1.0)
		var cy := r.get_center().y
		# a two-position switch: the lit half shows the value
		var half := Rect2(r.position + Vector2(8, 7), Vector2(r.size.x * 0.5 - 12, r.size.y - 14))
		if on: half.position.x = r.get_center().x + 4
		var sb := StyleBoxFlat.new(); sb.set_corner_radius_all(7)
		sb.bg_color = Color(0.35, 0.85, 0.45, 0.55) if on else Color(0.5, 0.6, 0.7, 0.3)
		b.draw_style_box(sb, half)
		HD.text(b, font, Vector2(r.position.x + r.size.x * 0.25, cy + 8), "OFF", 20, Color(0.92, 0.96, 1.0) if not on else Color(0.7, 0.8, 0.9, 0.5), 1, 5)
		HD.text(b, font, Vector2(r.position.x + r.size.x * 0.75, cy + 8), "ON", 20, Color(1, 0.95, 0.7) if on else Color(0.7, 0.8, 0.9, 0.5), 1, 5))
	b.gui_input.connect(func(ev: InputEvent):
		if (ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_right")) and not ev.is_echo():
			_set_opt(key, ev.is_action_pressed("ui_right")); b.accept_event())
	b.pressed.connect(func(): _set_opt(key, not settings[key]))
	b.focus_entered.connect(b.queue_redraw); b.focus_exited.connect(b.queue_redraw)
	b.focus_entered.connect(_info_for.bind(key))
	b.mouse_entered.connect(func(): b.grab_focus())
	h.add_child(b)
	var v := _label(22, Color(1, 0.85, 0.4)); v.custom_minimum_size = Vector2(40, 0); h.add_child(v)
	setting_rows[key] = { ctl = b, val = v, toggle = true }

## --settings-test, tabbed page: presets, CUSTOM, camera options and a key swap reach the game
func _pc_settings_test() -> void:
	var ok := true
	for t in tab_ids:
		_show_tab(t)
		var fo := get_viewport().gui_get_focus_owner()
		print("[settings-test] tab %s: %d rows, focus on %s" % [t, tab_pages[t].get_child_count(), fo.get_parent().get_child(0).text if fo and fo.get_parent().get_child(0) is Label else fo])
	_set_opt("gfx_preset", 0)
	if int(settings.shadows) != 0 or int(settings.gi) != 0: ok = false; print("[settings-test] FAIL low preset rows ", settings.shadows, " ", settings.gi)
	_set_opt("shadows", 3)
	if int(settings.gfx_preset) != 4: ok = false; print("[settings-test] FAIL preset should read CUSTOM, reads ", settings.gfx_preset)
	_set_opt("gfx_preset", 3)
	if int(settings.gfx_preset) != 3: ok = false; print("[settings-test] FAIL back to ULTRA ", settings.gfx_preset)
	_set_opt("fov", 70.0); _set_opt("cam_dist", 2); _set_opt("invert_x", true); _set_opt("pad_look", 150.0)
	if Game.cam and (Game.cam.base_fov != 70.0 or Game.cam.user_boom <= 0.0 or not Game.cam.invert_x or absf(Game.cam.pad_sens - 1.5) > 0.01):
		ok = false; print("[settings-test] FAIL camera ", Game.cam.base_fov, " ", Game.cam.user_boom, " ", Game.cam.invert_x, " ", Game.cam.pad_sens)
	PCS.apply_keys()
	var from := PCS.bind("jump", 0, "k:%d" % KEY_W)
	var has := func(a: String, pk: Key) -> bool:
		for e in InputMap.action_get_events(a): if e is InputEventKey and (e as InputEventKey).physical_keycode == pk: return true
		return false
	var jw: bool = has.call("jump", KEY_W)
	var fsp: bool = has.call("move_forward", KEY_SPACE)
	var pads := InputMap.action_get_events("jump").filter(func(e): return e is InputEventJoypadButton).size()
	print("[settings-test] bind W to jump: taken from %s, jump has W %s, forward has SPACE %s, jump pad buttons kept %d, prompt label %s" % [from, jw, fsp, pads, PCS.label("jump", "?")])
	if not (jw and fsp and pads > 0 and from == "MOVE FORWARD"): ok = false; print("[settings-test] FAIL key swap")
	PCS.bind("hook", 1, "m:%d" % MOUSE_BUTTON_MIDDLE)
	if InputMap.has_action("interact") and not InputMap.action_get_events("interact").any(func(e): return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE):
		ok = false; print("[settings-test] FAIL interact should follow USE / GRAPPLE")
	print("[settings-test] pc settings: ", "PASS" if ok else "FAIL")

## --pc-gfx-test (needs a real window and the Forward+ renderer, e.g. tools/hud_preview.tscn under xvfb): every graphics
## and display value goes through _set_opt and onto the viewport / environment / sun; prints what landed. (With no
## Game.main, a stand-in with an Environment and a sun is used.)
func _pc_gfx_test() -> void:
	print("[gfx-test] pc renderer: ", PCS.pc(), "  method ", RenderingServer.get_current_rendering_method())
	if Game.main == null:
		var gs := GDScript.new(); gs.source_code = "extends Node3D\nvar env: Environment\nvar sun: DirectionalLight3D\n"; gs.reload()
		var m := Node3D.new(); m.set_script(gs); add_child(m)
		m.env = Environment.new(); m.sun = DirectionalLight3D.new(); m.add_child(m.sun)
		Game.main = m
	var vp := get_viewport()
	for i in 4:
		_set_opt("gfx_preset", i)
		var env: Environment = Game.main.env
		print("[gfx-test] %s: taa %s msaa %d ssaa %d scale %.2f mode %d aniso %d lod %.1f | sdfgi %s ssao %s ssil %s vfog %s glow %s ssr-allowed %s | sun %d splits %.0f m" % [
			PCS.CHOICES.gfx_preset[i], vp.use_taa, vp.msaa_3d, vp.screen_space_aa, vp.scaling_3d_scale, vp.scaling_3d_mode, vp.anisotropic_filtering_level,
			vp.mesh_lod_threshold, env.sdfgi_enabled, env.ssao_enabled, env.ssil_enabled, env.volumetric_fog_enabled, env.glow_enabled, PCS.ssr_allowed,
			4 if Game.main.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS else 2, Game.main.sun.directional_shadow_max_distance])
	for k in ["aa", "render_scale", "upscaler"]:
		for i in PCS.CHOICES[k].size(): _set_opt(k, i)
	_set_opt("aa", 5); _set_opt("upscaler", 2); _set_opt("render_scale", 2)
	print("[gfx-test] FSR2 at 75%%: taa %s mode %d scale %.2f" % [vp.use_taa, vp.scaling_3d_mode, vp.scaling_3d_scale])
	_set_opt("brightness", 120.0)
	print("[gfx-test] brightness -> ", Game.main.env.adjustment_brightness)
	_set_opt("window_size", "1280x720")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4): return
	print("[gfx-test] windowed 1280x720 -> ", DisplayServer.window_get_size(), "  sizes offered ", PCS.sizes())
	for i in 4: _set_opt("vsync", i); print("[gfx-test] vsync %s -> %d" % [PCS.CHOICES.vsync[i], DisplayServer.window_get_vsync_mode()])
	_set_opt("fps_cap", 2); print("[gfx-test] fps cap -> ", Engine.max_fps)
	_set_opt("fps_cap", 0)
	for i in [1, 2, 0]:
		_set_opt("window_mode", i)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4): return
		print("[gfx-test] window mode %s -> %d, size %s" % [PCS.CHOICES.window_mode[i], DisplayServer.window_get_mode(), DisplayServer.window_get_size()])
	print("[gfx-test] done")
	get_tree().quit()
