extends Node
## a11y217: cutscene subtitles with the LARGE size or the SOLID backing. Cutscene lines sit on the black
## letterbox bar, which is 10.5 % of the screen (94 px at 1600x900). At LARGE (36 px) a two-line line is
## about 90 px tall and its box was moved up to 108 px, so the top line stood on the picture, past the bar,
## with no backing, and SOLID never reached cutscenes at all. Now, only with LARGE or SOLID picked, a dark
## backing in the bar's black (SOLID: almost opaque) sits behind any text that rises above the bar or is shown
## while the bars are not fully in. NORMAL + SOFT (the defaults) look exactly as before.
## `--a11y217-subs-log`: one line per cutscene subtitle (bars, text top vs bar top, backing shown) and a
## summary at exit.

var cs: Node
var back: ColorRect
var log_on := OS.get_cmdline_user_args().has("--a11y217-subs-log")
var last_text := ""
var n_lines := 0
var n_over := 0
var n_backed := 0
var worst := 0.0
var wait := false
var shot := ""          # --a11y217-shot=<prefix>: stills of the first cutscene line that rises past the bar (backing on / off)
var shot_state := 0
var shot_path_b := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50     # after Cutscenes has laid out its bars this frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y217-shot="): shot = a.substr(15)

func _settings() -> Array:
	var m: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if m == null or not ("settings" in m): return [false, false]
	return [int(m.settings.get("sub_size", 0)) == 1, int(m.settings.get("sub_bg", 0)) == 1]

func _process(_dt: float) -> void:
	if cs == null:
		cs = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if cs == null or not ("sub_rt" in cs) or cs.sub_rt == null: cs = null; return
	var sub: Control = cs.sub
	var rt: RichTextLabel = cs.sub_rt
	if back == null:
		back = ColorRect.new(); back.color = Color(0, 0, 0, 0); back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.visible = false
		sub.add_child(back); sub.move_child(back, 0)
	var showing := String(cs.playing) != "" and sub.modulate.a > 0.01 and rt.text != ""
	if not showing:
		back.visible = false; return
	var st: Array = _settings()
	var ch := rt.get_content_height()
	var cw := minf(rt.size.x, rt.get_content_width())
	var top := rt.size.y * 0.5 - ch * 0.5                     # text top, in sub's space (vertically centred)
	var bar: Control = cs.bar_bot
	var bar_top := bar.global_position.y - sub.global_position.y   # in sub's space too
	var over := maxf(0.0, bar_top - top)                        # px of text standing above the bar
	var full := float(cs.bars) >= 0.99
	var want: bool = (st[0] or st[1]) and (over > 2.0 or not full)
	if want:
		var pad := 10.0
		var y0 := top - pad
		var y1 := (bar_top if full else top + ch + pad)
		back.position = Vector2(rt.position.x + rt.size.x * 0.5 - cw * 0.5 - 22.0, y0)   # (subs322 may narrow the label inside the box)
		back.size = Vector2(cw + 44.0, maxf(0.0, y1 - y0) + (2.0 if full else 0.0))
		back.color = Color(0, 0, 0, 0.94 if st[1] else 0.72)
	back.visible = want
	if shot != "" and shot_state == 0 and want and full and over > 2.0:
		shot_state = 1; _shots()
	if log_on and rt.text != last_text and not wait:
		wait = true; return     # log a frame later, once the label has laid the new text out
	if log_on and rt.text != last_text:
		last_text = rt.text; n_lines += 1; wait = false
		if over > 2.0: n_over += 1
		if want: n_backed += 1
		worst = maxf(worst, over)
		print("[a11y217-subs] %s bars %.2f lines %d text_h %.0f over_bar %.0f px backing %s | %s" % [cs.playing, cs.bars, rt.get_line_count(), ch, over, want, rt.get_parsed_text().left(60)])

func _exit_tree() -> void:
	if log_on:
		var st: Array = _settings()
		print("[a11y217-subs] summary: size %s bg %s, cutscene lines %d, text above the bar %d (worst %.0f px), backed %d" % [
			"LARGE" if st[0] else "NORMAL", "SOLID" if st[1] else "SOFT", n_lines, n_over, worst, n_backed])

func _shots() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot + "backing.png")
	var keep := shot; shot = ""; set_process(false); back.color.a = 0.0; shot_path_b = keep + "before.png"
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path_b)
	get_tree().quit()
