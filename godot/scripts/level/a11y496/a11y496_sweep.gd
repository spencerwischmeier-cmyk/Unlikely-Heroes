extends Node
## a11y496 sweep (`--a11y496-sweep[=out.tsv]`, with --no-title --no-bots --no-cutscenes; quits when done): every toast,
## card, banner, prompt, objective and shop / settings text written on 2026-12-21 (a11y496_texts.gd, the longest wording
## each can take) put into the real HUD, at SUBTITLE SIZE NORMAL and LARGE, in a 1280x720 and a 2560x1440 window.
## Flags per text: CUT (runs past its card, box or the screen, or is shortened to "..."), WIDOW (the last line of a wrapped
## text is one short word), OVER <x> (its box crosses the boss bar, the open objective box or the subtitle).
const Texts := preload("res://scripts/level/a11y496/a11y496_texts.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")
const A496 := preload("res://scripts/level/a11y496/a11y496.gd")
const S322 := preload("res://scripts/level/subs322/subs322.gd")
const SIZES := [Vector2i(1280, 720), Vector2i(2560, 1440)]
var out := "/tmp/a11y496.tsv"
var rows: Array = []
var h
var _n := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a11y496-sweep="): out = a.get_slice("=", 1)
	if " ".join(OS.get_cmdline_user_args()).contains("--a11y496-shot="): get_viewport().disable_3d = true     # before the first (slow) software-drawn frame
	_run.call_deferred()

func _w(f: Font, s: String, fs: int) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

func _rect(c: Control, r: Rect2) -> Rect2: return c.get_global_transform() * r

func _boss_r() -> Rect2: return _rect(h.boss, Rect2(50, 12, 620, 62))
func _obj_r(text: String) -> Rect2:
	var tw := _w(h.body, text, 21)
	if tw > 540.0 and _w(h.body, text, 18) <= 540.0: tw = _w(h.body, text, 18)
	var two := tw > 540.0
	if two: tw = h.P496.even(h.body, text, 540.0, 18)      # a1047: as drawn, not the full 540
	return _rect(h.objective, Rect2(8, 14, clampf(tw + 92.0, 260.0, 640.0) + 22.0, 82.0 if two else 54.0))
func _subs_r(text: String) -> Rect2:
	var fs := 34 if h.sub_large else 25
	var wrap: float = S322.balanced_width(h.body, text, A497.sub_wrap() if h.sub_large else 620.0, fs)
	var sz: Vector2 = h.body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs)
	var hh := sz.y + 28.0
	var up := 22.0 if h.sub_large else 16.0
	return _rect(h.subs, Rect2(520 - minf(wrap, sz.x) * 0.5 - 28, 160 - hh - up, minf(wrap, sz.x) + 56.0, hh + up))

func _row(surf: String, text: String, r: Rect2, fl: Array, note := "") -> void:
	var vis := get_viewport().get_visible_rect()
	if r.has_area():
		if not vis.grow(0.5).encloses(r): fl.append("CUT off the screen")
		if surf != "objective" and r.intersects(_obj_r(Texts.LONG_OBJECTIVE)): fl.append("OVER objective")
		if surf == "banner" and r.intersects(_obj_r(Texts.WIDE_OBJECTIVE)): fl.append("OVER the widest objective")
		if r.intersects(_boss_r()): fl.append("OVER boss bar")
		if r.intersects(_rect(h.weapon, Rect2(8, 26, 376, 100))): fl.append("OVER weapon card")
		if surf != "subtitle" and r.intersects(_subs_r(Texts.LONG_LINE)): fl.append("OVER subtitle")
	rows.append([surf, "LARGE" if h.sub_large else "NORMAL", get_window().size, text.replace("\n", "\\n"), r, "; ".join(fl), note])
	_n[surf] = int(_n.get(surf, 0)) + 1

func _run() -> void:
	for k in 60: await get_tree().process_frame
	h = Game.hud
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y496-shot="): await _shot(a.get_slice("=", 1)); return
	get_tree().paused = true
	for win: Vector2i in SIZES:
		get_window().size = win
		for k in 40: await get_tree().process_frame     # hud93 lays its panels out every half second
		if h.h93: h.h93._layout()
		for large in [false, true]:
			h.sub_large = large
			await _toasts()
			for b in Texts.BANNERS: _banner(b[0], b[1])
			for o in Texts.OBJECTIVES: _objective(o)
			for p in Texts.PROMPTS: _prompt(p)
			_cards(); _shop(); _settings(); _subs()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("surface\tsubtitles\twindow\tflags\tscreen rect\tnote\ttext")
	var bad := {}
	for r in rows:
		f.store_line("%s\t%s\t%dx%d\t%s\t%s\t%s\t%s" % [r[0], r[1], r[2].x, r[2].y, r[5], "%d,%d %dx%d" % [r[4].position.x, r[4].position.y, r[4].size.x, r[4].size.y], r[6], r[3]])
		if r[5] != "":
			var key := "%s | %s | %s" % [r[0], r[5], r[3]]
			bad[key] = (bad.get(key, []) as Array) + ["%s@%d" % [r[1], r[2].y]]
	f.close()
	var many := {}      # subtitles by flag: count, not a line each
	for k: String in bad:
		if k.begins_with("subtitle"): many[k.get_slice(" | ", 1)] = int(many.get(k.get_slice(" | ", 1), 0)) + 1; continue
		print("[a11y496] BAD %s  (%s)" % [k, ", ".join(bad[k])])
	print("[a11y496] subtitles flagged: %s" % many)
	print("[a11y496] boss %s weapon %s objective %s subs %s" % [_boss_r(), _rect(h.weapon, Rect2(8, 26, 376, 100)), _obj_r(Texts.LONG_OBJECTIVE), _subs_r(Texts.LONG_LINE)])
	print("[a11y496] visible area %s, texts checked per surface (x4: two sizes, two windows) %s" % [get_viewport().get_visible_rect().size, _n])
	print("[a11y496-sweep] %d checks, %d texts flagged -> %s" % [rows.size(), bad.size(), out])
	get_tree().quit()

## `--a11y496-shot=<file.png>` (xvfb): the HUD at its fullest, LARGE subtitles, in the window it was launched in; no 3D
func _shot(file: String) -> void:
	RenderingServer.set_default_clear_color(Color(0.45, 0.55, 0.7))
	h.sub_large = true
	Game.objective_set.emit("a496", Texts.LONG_OBJECTIVE)
	for tt in [Texts.TOASTS[6], ["RED RING = BOOM", "Step out of the ring, or swing first (F): the wrench bats the Roller back at its friends."],
			["THE CITY IS YOURS", "24 things left. Q: Ping finds the nearest. Pause > Level Progress shows where."]]:
		h.toast_now(tt[0], tt[1], Color(1, 0.8, 0.3), 90.0)
	for k in 40:
		h.obj_t = 2.0; h.obj_k = 0.0; h.set_boss("CRANE BOT", 0.7); h.boss_a = 1.0; h.boss_intro = 3.0; h.wpn_pop = 0.0
		if h.h93: h.h93.wpn_idle = 0.0
		h.sub_who = "SKYHARBOR AUTHORITY"; h.sub_text = Texts.LONG_LINE; h.sub_t = 5.0; h.sub_a = 1.0
		for c in [h.objective, h.boss, h.subs]: c.queue_redraw()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("[a11y496] shot ", file)
	get_tree().quit()

func _toasts() -> void:
	for tt in Texts.TOASTS:
		for c in h.toast_box.get_children(): h.toast_box.remove_child(c); c.queue_free()
		var card: Control = h.toast_now(tt[0], tt[1], Color(1, 0.8, 0.3), 2.0)
		await get_tree().process_frame
		await get_tree().process_frame
		var d: Dictionary = card.get_meta("d")
		var fl := []
		var fs: int = h.T264.toast_fs(h.head, d.title, card.size.x - 80.0)
		var tw := _w(h.head, d.title, fs)
		if tw > card.size.x - 80.0: fl.append("CUT title %d px past the card" % int(tw - card.size.x + 80.0))
		var wrap: float = A496.even(h.body, d.sub, card.size.x - 96, 17)
		if d.sub != "":
			if A496.alone(h.body, d.sub, wrap, 17): fl.append("WIDOW")
			if 42.0 + h.body.get_multiline_string_size(d.sub, HORIZONTAL_ALIGNMENT_LEFT, wrap, 17).y > card.size.y: fl.append("CUT sub below the card")
		_row("toast", "%s // %s" % [d.title, d.sub], card.get_global_rect(), fl, "title %d px" % fs)
	for c in h.toast_box.get_children(): h.toast_box.remove_child(c); c.queue_free()

func _banner(title: String, sub: String) -> void:
	var w := maxf(_w(h.head, title, 56), _w(h.body, sub, A497.fs(22, 28))) + 120.0
	h.banner_title = title; h.banner_sub = sub; h.obj_text = Texts.WIDE_OBJECTIVE; h.obj_k = 0.0      # a1047: it gives way to an open objective
	h.I674.card = Rect2(30, 14, _w(h.body, Texts.WIDE_OBJECTIVE, 21) + 92.0, 54)
	h.banner_t = 0.0; h.I674.settle(h); h.banner_t = 2.0; h.I674.settle(h)
	_row("banner", "%s // %s" % [title, sub], _rect(h.banner, Rect2(640 - w * 0.5, 10, w, 116.0 if sub != "" else 84.0)), [])

func _objective(s: String) -> void:
	var fl := []
	var one := _w(h.body, s, 21) <= 540.0 or _w(h.body, s, 18) <= 540.0
	if not one:
		if S322.wrap_lines(h.body, s, 540.0, 18).size() > 2: fl.append("CUT third line")
		elif A496.alone(h.body, s, A496.even(h.body, s, 540.0, 18), 18): fl.append("WIDOW")
	var chip: float = h.P495.chip_w(s)
	if _w(h.body, s, 15) > chip: fl.append("CUT chip (%d px over)" % int(_w(h.body, s, 15) - chip))
	_row("objective", s, _obj_r(s), fl)

func _prompt(s: String) -> void:
	var lw := _w(h.head, s, 22) + 90.0
	_row("prompt", s, _rect(h.prompt, Rect2(320 - lw * 0.5, 6, lw, 48)), [])

## the side job and setpiece cards and their result stamps: fixed boxes at the top centre / upper middle
func _cards() -> void:
	var vs := get_viewport().get_visible_rect().size
	for c in Texts.JOB_LINES:
		_row("job card", c, Rect2(), ["CUT %d px" % int(_w(h.body, c, 16) - 416.0)] if _w(h.body, c, 16) > 416.0 else [])
	for c in Texts.PIECE_LINES:
		_row("setpiece card", c, Rect2(), ["CUT %d px" % int(_w(h.body, c, 16) - 436.0)] if _w(h.body, c, 16) > 436.0 else [])
	for c in Texts.RESULTS:
		var fl := []
		if _w(h.head, c[0], 32) > 440.0: fl.append("CUT title %d px" % int(_w(h.head, c[0], 32) - 440.0))
		if _w(h.body, c[1], 17) > 440.0: fl.append("CUT line %d px" % int(_w(h.body, c[1], 17) - 440.0))
		_row("result stamp", "%s // %s" % [c[0], c[1]], Rect2(vs.x * 0.5 - 235 * A497.card(), vs.y * A497.result_y(0.26) - 55 * A497.card(), 470 * A497.card(), 110 * A497.card()), fl)

## Gizmart's info line: two lines at 17 px across the panel (gizmart.gd _draw_panel)
func _shop() -> void:
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	var wrap: float = (g.panel.size.x if g and g.get("panel") is Control and g.panel.size.x > 200.0 else 700.0) - 68.0
	for s in Texts.SHOP:
		var fl := []
		if S322.wrap_lines(h.body, s, wrap, 17).size() > 2: fl.append("CUT third line")
		if A496.alone(h.body, s, A496.tidy(h.body, s, wrap, 17), 17): fl.append("WIDOW")
		_row("shop line", s, Rect2(), fl, "wrap %d" % int(wrap))

## the settings page's help panel (menus.gd _draw_info: 19 px, the panel's own width and height)
func _settings() -> void:
	var PCS := preload("res://scripts/pc_settings.gd")
	var M := preload("res://scripts/systems/menus.gd")
	var all: Array = Texts.DIFFICULTY.duplicate()
	for k in Texts.SETTINGS: all.append(PCS.INFO[k][0])
	for s: String in all:
		var fl := []
		var w := A496.tidy(h.body, s, 427.0, 19)
		if A496.alone(h.body, s, w, 19): fl.append("WIDOW")
		if 98.0 + h.body.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, 19).y > 690.0: fl.append("CUT below the panel")
		_row("settings help", s, Rect2(), fl)
	# rows of the MOVES & BOT FILE page and Gizmart's shelf: two lines each
	var live: Array = []
	for m in M.MOVES: live.append([m[3], 640.0, 17])
	for b in M.BOTS: live.append([b[3], 960.0, 17])
	for m in Texts.MOVES: live.append([m, 640.0, 17])
	for b in Texts.BOTS: live.append([b, 960.0, 17])
	for d in Texts.SHELF: live.append([d, 470.0, 16])
	for id in preload("res://scripts/systems/upgrades.gd").ITEMS: live.append([preload("res://scripts/systems/upgrades.gd").ITEMS[id].desc, 470.0, 16])
	for e in live:
		var fl := []
		var w := A496.tidy(h.body, e[0], e[1], e[2])
		if S322.wrap_lines(h.body, e[0], w, e[2]).size() > 2: fl.append("CUT third line")
		if A496.alone(h.body, e[0], w, e[2]): fl.append("WIDOW")
		_row({ 640.0: "moves row", 960.0: "bot row", 470.0: "shelf row" }[e[1]], e[0], Rect2(), fl)

## spoken lines: every line in script.json plus the new PA lines
func _subs() -> void:
	Snd._load_script()
	var lines: Array = Texts.SPOKEN.duplicate()
	for id in Snd.script_lines: lines.append(Snd.subtitle(id))
	var fs := 34 if h.sub_large else 25
	for s: String in lines:
		var fl := []
		if s == "": continue
		var wrap: float = S322.balanced_width(h.body, s, A497.sub_wrap() if h.sub_large else 620.0, fs)
		if A496.alone(h.body, s, wrap, fs): fl.append("WIDOW")
		_row("subtitle", s, _subs_r(s), fl, "%d lines" % S322.wrap_lines(h.body, s, wrap, fs).size())
