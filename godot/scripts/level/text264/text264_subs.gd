extends Node
## text264: every voiced line's subtitle measured at both sizes (`--text264-subs[=out]`, quits when done).
## HUD subtitles (hud._draw_subs: 25 px in 620 px, LARGE 34 px in 760 px, box grows up from y 160 with the name
## tag above it) and cutscene subtitles (cutscenes.gd sub_rt: "NAME   text" in a 1240 px box, 84 px tall at 27 px,
## 108 px at LARGE 36 px). Prints lines and how many px a line runs past its box / the screen top.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	for k in 30: await get_tree().process_frame
	var out := "/tmp/text264_subs.txt"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--text264-subs="): out = a.get_slice("=", 1)
	var h = Game.hud
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var cf: Font = cs.sub_rt.get_theme_font("normal_font") if cs and cs.sub_rt else h.body
	var xf: Transform2D = (h.subs as CanvasItem).get_global_transform_with_canvas()
	Snd._load_script()
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("# id\tspeaker\thud lines N/L\thud top px N/L (<0 cut)\tcutscene lines N/L\tcutscene px over box N/L (>0 cut)\ttext")
	var bad := 0
	for id in Snd.script_lines:
		var sp: String = Snd.script_lines[id][0]
		var text: String = Snd.subtitle(id)
		var row := []
		for large in [false, true]:
			var fs := 34 if large else 25
			var wrap := 760.0 if large else 620.0
			var sz: Vector2 = h.body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs)
			var nfs := 24 if large else 18
			var top: float = (xf * Vector2(0, 160.0 - (sz.y + 28.0) - 16.0 - (nfs - 18))).y
			var cfs := 36 if large else 27
			var who: String = h.SPEAKER_NAMES.get(sp, sp.to_upper())
			var csz: Vector2 = cf.get_multiline_string_size(who + "   " + text, HORIZONTAL_ALIGNMENT_CENTER, 1240.0, cfs)
			var box := 108.0 if large else 84.0
			row.append([int(round(sz.y / h.body.get_height(fs))), int(top), int(round(csz.y / cf.get_height(cfs))), int(csz.y - box)])
		if row[1][1] < 0 or row[1][3] > 0: bad += 1
		f.store_line("%s\t%s\t%d/%d\t%d/%d\t%d/%d\t%d/%d\t%s" % [id, sp, row[0][0], row[1][0], row[0][1], row[1][1], row[0][2], row[1][2], row[0][3], row[1][3], text])
	f.close()
	print("[text264-subs] %d lines, %d cut at LARGE -> %s" % [Snd.script_lines.size(), bad, out])
	# every line again in the real cutscene label (cutscenes.gd sub_rt) at both sizes: what the player sees
	if cs and cs.sub_rt:
		var rt: RichTextLabel = cs.sub_rt
		for large in [false, true]:
			var fs := 36 if large else 27
			rt.add_theme_font_size_override("normal_font_size", fs); rt.add_theme_font_size_override("italics_font_size", fs)
			cs.sub.offset_top = -116 if large else -92
			cs.sub.modulate.a = 1.0
			var cut := 0
			var most := 0
			for id in Snd.script_lines:
				var who: String = cs.SPEAKER_NAMES.get(Snd.script_lines[id][0], String(Snd.script_lines[id][0]).to_upper()) if "SPEAKER_NAMES" in cs else String(Snd.script_lines[id][0]).to_upper()
				rt.text = ("[color=#ffaa55]%s[/color]   %s" % [who, Snd.subtitle(id)]) if who != "" else "[i]%s[/i]" % Snd.subtitle(id)
				await get_tree().process_frame
				await get_tree().process_frame
				most = maxi(most, rt.get_line_count())
				if rt.get_content_height() > rt.size.y + 1.0:
					cut += 1
					print("[text264-subs] cutscene %s CUT %.0f px: %s" % ["LARGE" if large else "NORMAL", rt.get_content_height() - rt.size.y, id])
			print("[text264-subs] cutscene label %s: %d lines checked, most %d lines, %d cut" % ["LARGE" if large else "NORMAL", Snd.script_lines.size(), most, cut])
		rt.text = ""; cs.sub.modulate.a = 0.0
	# Dodger's shot-rating pop (dodger.gd pop_label / pop_sub / bonus_label): right-anchored labels, longest texts
	var dg: Node = Game.main.find_child("Dodger", true, false) if Game.main else null
	if dg == null:
		for n in get_tree().root.find_children("*", "Node", true, false):
			if "pop_sub" in n: dg = n; break
	if dg and dg.pop_sub:
		var vis := get_viewport().get_visible_rect()
		for pair in [[dg.pop_sub, "MULTI KILL  ·  AIR SHOT  ·  LONG SHOT  45 m"], [dg.pop_sub, "QUAD KILL  ·  AIR SHOT  ·  LONG SHOT  30 m"], [dg.pop_label, "10/10"], [dg.bonus_label, "CHAIN OF 12   +120 SPROCKETS"]]:
			var l: Label = pair[0]
			l.text = pair[1]
			for k in 3: await get_tree().process_frame
			var lf: Font = l.get_theme_font("font"); var lfs := l.get_theme_font_size("font_size")
			var w := lf.get_string_size(pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
			var gr := l.get_global_rect()
			var x0 := gr.position.x + (gr.size.x - w) * (0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
			l.text = ""
			print("[text264-subs] dodger pop '%s' %d px: x %.0f..%.0f of %.0f -> %s" % [pair[1], int(w), x0, x0 + w, vis.size.x, "OFF %.0f px" % (x0 + w - vis.end.x) if x0 + w > vis.end.x else "fits"])
	# the long toast titles a story run showed (hud toast cards); the text264 logger, if on, reads their fit
	for tt in ["TURBINE 1 SPINNING UP - KEEP BOTS OFF THE BREAKER", "R: PING IT! DODGER FINDS THE WEAK POINT", "BOT FILE + PLATED ROLLER (PAUSE MENU)",
			"DISH 2/3 - LAST CRANK IS UP THE SPIRE", "MARKET TERRACE IS BREATHING AGAIN", "A TIP FROM A GRATEFUL SHOPKEEPER", "LUCKY WASHER  3/17"]:
		var card: Control = Game.hud.toast_now(tt, "", Color(1, 0.8, 0.3), 1.0)
		for k in 20: await get_tree().process_frame
		print("[text264-subs] toast '%s' -> card '%s' / '%s'" % [tt, card.get_meta("d").title, card.get_meta("d").sub])
	for k in 10: await get_tree().process_frame
	get_tree().quit()
