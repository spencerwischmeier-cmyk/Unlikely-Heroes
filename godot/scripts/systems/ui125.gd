extends Node
## ui125 (`--no-ui125` turns the runtime pass off): crisp, clean menu and HUD text, most of all on phones.
##   - cutscene subtitles and cutscene titles now use the same Nunito / Lilita fonts as the rest of the UI
##     (cutscenes.gd asked for system fonts; a browser has none, so they fell back to a thin default face).
##   - small touch screens (844x390 and the like draw the 1600x900 layout at 0.43x): the HUD corner panels,
##     subtitles and cards are scaled up (hud93's S, see hud_boost) so objective and subtitle text stay
##     legible; the cap keeps them tucked in their corners.
##   - the HUD fades out behind the pause menu, its pages and the Gizmart shop, so no half-hidden toast,
##     objective or subtitle peeks round the edge of a card.
## Debug: `--ui125-shots=<prefix>` walks the screens (HUD + subtitle, pause, settings, moves, progress, Gizmart)
## and saves one still of each as <prefix><name>.png, then quits (use with --no-title; the title takes --shot).

static var on: bool = not OS.get_cmdline_user_args().has("--no-ui125")

const F861 := preload("res://scripts/level/f861/f861.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")
const Device := preload("res://scripts/device.gd")
static var _fc := {}
var _shots := ""

## Nunito at a calmer weight than the HUD body face: for running subtitles (the HUD's 850 clogs under an outline).
static func sub_font() -> Font:
	return _var("sub", 720, false)

static func italic_font() -> Font:
	return _var("subi", 640, true)

static func head_font() -> Font:
	return HD.head_font()

static func _var(key: String, weight: int, slant: bool) -> Font:
	if _fc.has(key): return _fc[key]
	var base: Font = load("res://fonts/Nunito.ttf")
	var f: Font = base
	if base != null:
		var fv := FontVariation.new(); fv.base_font = base
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		if slant: fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
		f = fv
	else: f = HD.body_font()
	_fc[key] = f
	return f

var menus: Node
var giz: Node
var hud_a := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui125-shots="): _shots = a.substr(14)
	if _shots != "": _walk.call_deferred()
	if not on: set_process(false)

## HUD panel scale on a small touch screen: 0.7 normally, up to 1.0 so a panel is never drawn smaller than ~0.42x
## of the 1600x900 layout on the real screen (hud93 multiplies its own scale by nothing else; it asks here).
static func hud_scale(base: float) -> float:
	if not on or not Device.touch(): return base
	var win := Vector2(((Engine.get_main_loop() as SceneTree).root).size)
	var k := minf(win.x / 1600.0, win.y / 900.0)
	if k <= 0.0 or k >= 0.6: return base
	return clampf(0.42 / k, base, 1.0)

## How much a card `base` big scales up to fill a small touch screen (1 elsewhere, at most 1.4; menus.gd does the same for its pages).
static func panel_fit(base: Vector2) -> float:
	if not on or not Device.touch(): return 1.0
	var vs: Vector2 = ((Engine.get_main_loop() as SceneTree).root).get_visible_rect().size
	return clampf(minf(vs.x * 0.96 / base.x, vs.y * 0.97 / base.y), 1.0, 1.4)

## subtitles a quarter bigger again on a boosted (small touch) screen
static func subs_mul() -> float:
	return 1.25 if hud_scale(0.7) > 0.71 else 1.0

var _tidy := false

## Menu hint and caption labels were plain, 70-85% opaque and without an outline: they sank into the 3D scene behind the
## title and the page cards. Make them near opaque with the same dark outline as the other text.
func _tidy_labels() -> void:
	var todo: Array = []
	for n in ["title_root", "settings_root", "moves_root", "progress_root", "pause_root"]:
		var r = menus.get(n)
		if r is Node: todo.append(r)
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		var l := n as Label
		if l == null: continue
		var fsz := l.get_theme_font_size("font_size")
		var ol := l.get_theme_constant("outline_size")
		if ol <= 6 and fsz <= 22:
			var c := l.get_theme_color("font_color")
			if c.a < 0.95: l.add_theme_color_override("font_color", Color(c.r, c.g, c.b, 0.96))
			ol = 7
		l.add_theme_constant_override("outline_size", maxi(2, mini(ol, roundi(fsz * 0.2))))

func _process(dt: float) -> void:
	if menus == null or giz == null:
		for c in get_parent().get_children():
			var sc: Script = c.get_script()
			if sc == null: continue
			if sc.resource_path.ends_with("systems/menus.gd"): menus = c
			elif sc.resource_path.ends_with("systems/gizmart.gd"): giz = c
		return
	if not _tidy:
		_tidy = true
		_tidy_labels()
	var hud = Game.hud
	if hud == null or not ("root" in hud): return
	var modal: bool = menus.state in ["pause", "settings", "moves", "progress"] or int(giz.open_i) >= 0
	hud_a = move_toward(hud_a, 0.0 if modal else 1.0, dt * (9.0 if modal else 6.0))
	var r: Control = hud.root
	if absf(r.modulate.a - hud_a) > 0.001: r.modulate.a = hud_a
	if F861.ON:      # f861: what hangs beside the root goes with it (dodger_ping's chip)
		for c in hud.get_children():
			if c is Control and c != r and absf(c.modulate.a - hud_a) > 0.001: c.modulate.a = hud_a

# ---------------------------------------------------------------- debug stills
func _snap(name: String) -> void:
	for i in 8:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots + name + ".png")
	print("[ui125] saved ", _shots + name)

func _wait(s: float) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, s, true, false, true): return

func _walk() -> void:
	while Game.player == null or Game.hud == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var menus: Node = null
	for c in get_parent().get_children():
		var s: Script = c.get_script()
		if s and s.resource_path.ends_with("systems/menus.gd"): menus = c
	await _wait(6.0)
	Game.hud._subtitle("x", "vesk", "Dodger, hold the door! I think the whole crane is about to come down on us.")
	Game.hud.toast("NEW WRENCH PAGE", "Grab it from the crate to learn a new swing.", Color(1, 0.82, 0.3), 6.0, "")
	await _wait(1.2)
	await _snap("hud")
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs:
		cs.sub_rt.text = "[color=#%s]FOREMAN GRUDD[/color]   Bolt it down, boys! Nobody leaves Skyharbor without a receipt." % cs.SPEAKER_COLORS["grudd"].to_html(false)
		cs.sub.modulate.a = 1.0; cs.sub_t = 999.0; await _wait(0.8)
		await _snap("cutsub")
		cs.sub.modulate.a = 0.0; cs.sub_t = 0.0
	menus.open_pause(); await _wait(1.0)
	await _snap("pause")
	menus._open_settings(); await _wait(0.8)
	await _snap("settings")
	menus._close_settings(); await _wait(0.4)
	menus._open_moves(); await _wait(0.8)
	await _snap("moves")
	menus._close_moves(); await _wait(0.4)
	menus._open_progress(); await _wait(0.8)
	await _snap("progress")
	menus._close_progress(); menus.close_pause(); await _wait(0.4)
	var g: Node = Game.main.get_node_or_null("Gizmart")
	if g and not g.kiosks.is_empty():
		Game.add_nuts(900)
		g._open(0, false); await _wait(1.0)
		await _snap("gizmart")
	get_tree().quit()
