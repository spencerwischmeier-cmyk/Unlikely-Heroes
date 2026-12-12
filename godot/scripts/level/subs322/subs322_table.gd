extends Node
## subs322: every scripted line measured as a subtitle, without playing the level (`--subs322-table[=out]`, quits).
## Per line: speaker and the name each box shows, characters, voice length, reading time (max(1.2 s, chars / 15)),
## how long the HUD box holds it (hud._subtitle) and the cutscene box (cutscenes._on_line), and the wrap at both
## sizes in both boxes: line count, the shortest line in words (1 = a lone word left on a line) and the widest
## line against the narrowest (balance).

const S := preload("res://scripts/level/subs322/subs322.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	for k in 30: await get_tree().process_frame
	var out := "/tmp/subs322_table.tsv"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--subs322-table="): out = a.get_slice("=", 1)
	var h = Game.hud
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var cf: Font = cs.sub_rt.get_theme_font("normal_font") if cs and cs.sub_rt else h.body
	Snd._load_script()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("id\tspeaker\thud_name\tcut_name\tchars\tvoice_s\tneed_s\thud_hold_old\thud_hold_new\tcut_hold\thud_lines_N\thud_lines_L\thud_lone_N\thud_lone_L\thud_lone_N_new\thud_lone_L_new\tcut_lines_N\tcut_lines_L\tcut_lone_N\tcut_lone_L\ttext")
	var c := {lines = 0, voiced = 0, short_old = 0, short_new = 0, lone_old = 0, lone_new = 0, cut_short = 0, names = {}}
	for id in Snd.script_lines:
		var sp: String = Snd.script_lines[id][0]
		var text: String = Snd.subtitle(id)
		if text == "": continue
		c.lines += 1
		var vs := 0.0
		if Snd.has_voice(id): vs = (load(Snd.vpath(id)) as AudioStream).get_length(); c.voiced += 1
		var need := S.need(text)
		var old_hold := 1.2 + text.length() * 0.06
		var new_hold := maxf(need, vs + S.TAIL)
		var cut_hold := maxf(1.5, (vs if vs > 0.0 else 0.8 + text.length() * 0.065) + 0.2)
		if old_hold < need - 0.01: c.short_old += 1
		if old_hold < vs - 0.05: c.short_old += 0   # (counted in the live log as "voice outlasts")
		if cut_hold < need - 0.01: c.cut_short += 1
		var hn: String = h.SPEAKER_NAMES.get(sp, sp.to_upper())
		var cn: String = cs.SPEAKER_NAMES.get(sp, sp.to_upper()) if cs else ""
		c.names[sp] = "%s / %s" % [hn, cn]
		var row := []
		for large in [false, true]:
			var fs := 34 if large else 25
			var wrap := 760.0 if large else 620.0
			var a := S.wrap_lines(h.body, text, wrap, fs)
			var b := S.wrap_lines(h.body, text, S.balanced_width(h.body, text, wrap, fs), fs)
			row.append([a.size(), S.lone(a), S.lone(b)])
		var crow := []
		for large in [false, true]:
			var cfs := 36 if large else 27
			var lines := S.wrap_lines(cf, (cn + "   " if cn != "" else "") + text, 1240.0, cfs)
			crow.append([lines.size(), S.lone(lines)])
		if row[0][1] == 1 or row[1][1] == 1: c.lone_old += 1
		if row[0][2] == 1 or row[1][2] == 1: c.lone_new += 1
		f.store_line("%s\t%s\t%s\t%s\t%d\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s" % [id, sp, hn, cn, text.length(), vs, need, old_hold, new_hold, cut_hold,
			row[0][0], row[1][0], row[0][1], row[1][1], row[0][2], row[1][2], crow[0][0], crow[1][0], crow[0][1], crow[1][1], text])
	f.close()
	print("[subs322-table] %d lines (%d voiced) -> %s" % [c.lines, c.voiced, out])
	print("[subs322-table] HUD hold under reading time (old rule): %d; cutscene hold under reading time: %d" % [c.short_old, c.cut_short])
	print("[subs322-table] lone word on a HUD line (either size): old wrap %d, balanced wrap %d" % [c.lone_old, c.lone_new])
	for sp in c.names: print("[subs322-table] speaker %s -> %s" % [sp, c.names[sp]])
	await _shapes(h)
	get_tree().quit()

## 16:9 / 21:9 / 16:10 at both subtitle sizes: the longest HUD line's box and Dodger's longest rating line on screen
func _shapes(h) -> void:
	var dg: Node = null
	for n in Game.main.get_children(): if "pop_sub" in n and n.pop_sub != null: dg = n
	var longest := ""
	for id in Snd.script_lines: if Snd.subtitle(id).length() > longest.length(): longest = Snd.subtitle(id)
	for sz in [Vector2i(1600, 900), Vector2i(2100, 900), Vector2i(1600, 1000)]:
		get_tree().root.size = sz
		for large in [false, true]:
			h.sub_large = large
			h._subtitle("", "dodger", longest); h.sub_a = 1.0
			if dg: dg.pop_sub.text = "MULTI KILL  ·  AIR SHOT  ·  LONG SHOT  45 m"
			for k in 6: await get_tree().process_frame
			var vis := get_viewport().get_visible_rect()
			var xf: Transform2D = (h.subs as CanvasItem).get_global_transform_with_canvas()
			var fs := 34 if large else 25
			var wrap := 760.0 if large else 620.0
			if S.on: wrap = S.balanced_width(h.body, longest, wrap, fs)
			var bs: Vector2 = h.body.get_multiline_string_size(longest, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs)
			var w := minf(wrap, bs.x) + 56.0
			var r := xf * Rect2(520 - w * 0.5, 160 - bs.y - 28.0 - 24.0, w, bs.y + 28.0 + 24.0)
			var pop := "-"
			if dg:
				var l: Label = dg.pop_sub
				var tw := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				var gr := l.get_global_rect()
				var x1 := gr.position.x + (gr.size.x + tw) * 0.5
				pop = "text right edge %.0f of %.0f (%s)" % [x1, vis.end.x, "fits" if x1 <= vis.end.x else "OFF %.0f" % (x1 - vis.end.x)]
				dg.pop_sub.text = ""
			var inside := vis.encloses(r)
			print("[subs322-table] %dx%d %s: HUD sub box (with name tag) %s %s; Dodger pop line %s" % [sz.x, sz.y, "LARGE" if large else "NORMAL", r, "inside" if inside else "OFF SCREEN", pop])
	h.sub_t = 0.0; h.sub_large = false
