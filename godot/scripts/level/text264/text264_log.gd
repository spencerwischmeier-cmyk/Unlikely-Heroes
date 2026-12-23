extends Node
## text264: every word the player reads, logged as it is drawn (`--text264-log[=out]`).
## Two one-line hooks in ui/hud_draw.gd (HD.text, HD.panel) hand every HUD / menu / card string and panel to this
## node while it exists (Engine meta "t264"); nothing changes when the logger is off.
## Per unique (surface, text, size) it keeps when it was first seen and how well it fits once settled (the
## smallest overflow seen, so slide-in animations don't count):
##   OFF n  - n px of the text lies outside the visible screen
##   BOX n  - the text sits on a panel but sticks n px out of its side
## Also logs the HUD's own text state (objective, toasts, banner, prompt, subtitle, boss name) per surface, the
## subtitle box against the screen top, and visible Label / Button text with its screen rect.
## Options: `--text264-size=WxH` resizes the window first (16:10 = 1920x1200), `--text264-large` turns on Large
## subtitles, `--text264-secs=N` quits after N s. The file is rewritten every 5 s (story-auto runs end by timeout).

var out := "/tmp/text264.txt"
var secs := 0.0
var large := false
var t := 0.0
var items := {}        # key -> {surf, text, size, first, n, off, box}
var states := {}       # "surface\ttext" -> first t
var sub_fit := {}      # subtitle text -> min top px
var frame := []        # [ci, Rect2 local, text, size]
var panels := {}       # ci id -> [Rect2]
var _write_t := 0.0

func _ready() -> void:
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--text264-log="): out = a.get_slice("=", 1)
		elif a.begins_with("--text264-secs="): secs = float(a.get_slice("=", 1))
		elif a == "--text264-large": large = true
		elif a.begins_with("--text264-size="):
			var p := a.get_slice("=", 1).split("x")
			get_window().size = Vector2i(int(p[0]), int(p[1]))
	Engine.set_meta("t264", self)
	print("[text264] logging to %s, visible rect %s" % [out, get_viewport().get_visible_rect()])

func _exit_tree() -> void:
	if Engine.has_meta("t264"): Engine.remove_meta("t264")
	_write()

func txt(ci: CanvasItem, f: Font, p: Vector2, s: String, size: int) -> void:
	if s.strip_edges() == "": return
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	frame.append([ci, Rect2(p.x, p.y - f.get_ascent(size), w, f.get_height(size)), s, size])

func pan(ci: CanvasItem, r: Rect2) -> void:
	var id := ci.get_instance_id()
	if not panels.has(id): panels[id] = []
	panels[id].append(r)

func _scrolled(n: Node) -> bool:
	var p := n.get_parent()
	for k in 8:
		if p == null: return false
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

var _hud_names := {}
func _surface(ci: CanvasItem) -> String:
	if Game.hud != null and _hud_names.is_empty():
		for pr in Game.hud.get_property_list():
			if pr.type == TYPE_OBJECT:
				var o = Game.hud.get(pr.name)
				if o is CanvasItem: _hud_names[o.get_instance_id()] = String(pr.name)
	var hn: String = _hud_names.get(ci.get_instance_id(), "")
	if hn != "": return "hud/" + hn
	if Game.hud != null and ci.get_parent() != null and ci.get_parent() == Game.hud.get("toast_box"): return "hud/toast"
	var n: Node = ci
	for k in 6:
		if n == null: break
		var s: Script = n.get_script()
		if s != null and s.resource_path != "":
			return "%s/%s" % [s.resource_path.get_file().get_basename(), ci.name]
		n = n.get_parent()
	return String(ci.name)

## a799: text of two different surfaces drawn over each other, by pair: [frames in a row, longest run in s, first s, px, both rects]
var laps := {}
var _lap_f := 0
func _laps(vis: Rect2) -> void:
	_lap_f += 1
	if _lap_f % 4 != 0: return
	var a := []
	for it in frame:
		if not is_instance_valid(it[0]) or not (it[0] as CanvasItem).is_visible_in_tree() or _scrolled(it[0]): continue
		var r: Rect2 = it[1]
		if absf(r.get_center().x) < 1.0 or absf(r.position.x) < 1.0: continue
		var ci: CanvasItem = it[0]
		var al := ci.self_modulate.a; var q: Node = ci
		while q is CanvasItem: al *= (q as CanvasItem).modulate.a; q = q.get_parent()
		if al < 0.35: continue
		a.append([_surface(ci), ci.get_global_transform_with_canvas() * r, String(it[2])])
	var h = Game.hud
	if h != null and h.sub_a > 0.5 and h.sub_text != "" and (h.subs as CanvasItem).is_visible_in_tree():
		var fs := 34 if h.sub_large else 25
		var wr: float = h.A497.sub_wrap() if h.sub_large else 620.0
		if h.S322.on: wr = h.S322.balanced_width(h.body, h.sub_text, wr, fs)
		var sz: Vector2 = h.body.get_multiline_string_size(h.sub_text, HORIZONTAL_ALIGNMENT_CENTER, wr, fs)
		var c: Control = h.subs; var w := minf(wr, sz.x) + 56.0
		a.append(["SUBBOX", c.get_global_transform_with_canvas() * Rect2(520 - w * 0.5, 160.0 - sz.y - 28.0, w, sz.y + 28.0), String(h.sub_text)])
	var now := {}
	for i in a.size():
		for j in range(i + 1, a.size()):
			if a[i][0] == a[j][0]: continue
			if "subs" in String(a[i][0]) and a[j][0] == "SUBBOX" or "subs" in String(a[j][0]) and a[i][0] == "SUBBOX": continue
			var x: Rect2 = (a[i][1] as Rect2).intersection((a[j][1] as Rect2).grow(-2.0))
			if x.size.x < 4.0 or x.size.y < 5.0: continue
			var k := "%s\t%s\t%s\t%s" % [a[i][0], a[i][2], a[j][0], a[j][2]]
			now[k] = true
			if not laps.has(k): laps[k] = [0.0, 0.0, t, 0, "", t]
			var l: Array = laps[k]
			if l[0] < 0.0: l[0] = 0.0; l[5] = t
			l[0] = t - float(l[5])
			if l[0] >= l[1]: l[1] = l[0]; l[3] = int(x.get_area()); l[4] = "%s %s" % [Rect2i(a[i][1]), Rect2i(a[j][1])]
	for k in laps: if not now.has(k): laps[k][0] = -1.0

func _process(dt: float) -> void:
	t += dt
	_laps(get_viewport().get_visible_rect())
	var vis := get_viewport().get_visible_rect()
	for it in frame:
		if not is_instance_valid(it[0]): continue
		var ci: CanvasItem = it[0]
		if not ci.is_visible_in_tree(): continue
		var r: Rect2 = it[1]
		var xf := ci.get_global_transform_with_canvas()
		var sr: Rect2 = xf * r
		var off := maxf(0.0, maxf(vis.position.x - sr.position.x, sr.end.x - vis.end.x))
		off = maxf(off, maxf(vis.position.y - sr.position.y, sr.end.y - vis.end.y))
		var box := 0.0
		var best := 0.0
		for pr in panels.get(ci.get_instance_id(), []):
			var ix: Rect2 = (pr as Rect2).intersection(r)
			if ix.get_area() > best:
				best = ix.get_area()
				box = maxf(0.0, maxf(pr.position.x - r.position.x, r.end.x - pr.end.x))
		if _scrolled(ci): off = 0.0     # rows of a scroll list sit off screen until scrolled to
		if absf(r.get_center().x) < 1.0 or absf(r.position.x) < 1.0: off = 0.0   # drawn around a draw_set_transform origin: can't place it
		var surf := _surface(ci)
		var key := "%s|%s|%d" % [surf, it[2], it[3]]
		if not items.has(key): items[key] = {surf = surf, text = it[2], size = it[3], first = t, n = 0, off = off, box = box, w = r.size.x}
		var e: Dictionary = items[key]
		e.n += 1; e.off = minf(e.off, off); e.box = minf(e.box, box)
	frame.clear(); panels.clear()
	_states()
	_labels(vis)
	_write_t += dt
	if _write_t > 5.0: _write_t = 0.0; _write()
	if secs > 0.0 and t > secs: _write(); get_tree().quit()

func _state(surf: String, s: String) -> void:
	if s.strip_edges() == "": return
	var k := surf + "\t" + s.replace("\n", "\\n")
	if not states.has(k): states[k] = t

var _cs_text := ""
var _cs_age := 0
var cs_fit := {}       # cutscene subtitle text -> [lines, px cut off]
func _cutscene_sub() -> void:
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs == null or not ("sub_rt" in cs) or cs.sub_rt == null: return
	var rt: RichTextLabel = cs.sub_rt
	if large and int(rt.get_theme_font_size("normal_font_size")) != 36:     # what menus.gd does for SUBTITLE SIZE: LARGE
		rt.add_theme_font_size_override("normal_font_size", 36); rt.add_theme_font_size_override("italics_font_size", 36)
		cs.sub.offset_top = -116
	if (cs.sub as Control).modulate.a < 0.5 or rt.text == "": return
	if rt.text != _cs_text: _cs_text = rt.text; _cs_age = 0; return
	_cs_age += 1
	if _cs_age < 3: return
	var k := rt.get_parsed_text()
	_state("cutscene_sub", k)
	var cut := rt.get_content_height() - rt.size.y
	cs_fit[k] = [rt.get_line_count(), maxf(float(cs_fit.get(k, [0, -999.0])[1]), cut)]

func _states() -> void:
	_cutscene_sub()
	var h = Game.hud
	if h == null: return
	if large: h.sub_large = true
	_state("objective", h.obj_text)
	_state("banner", h.banner_title + ("  //  " + h.banner_sub if h.banner_sub != "" else ""))
	_state("prompt", h.prompt_text)
	_state("boss", h.boss_name)
	for c in h.toast_box.get_children():
		if c.has_meta("d"):
			var d: Dictionary = c.get_meta("d")
			_state("toast", String(d.title) + ("  //  " + String(d.sub) if String(d.sub) != "" else ""))
	if h.sub_a > 0.5 and h.sub_text != "":
		_state("subtitle", "%s: %s" % [h.sub_who, h.sub_text])
		# the box grows upward from y 160 in the subs control (hud._draw_subs); its name tag sits 16+ px above it
		var fs := 34 if h.sub_large else 25
		var wrap := 760.0 if h.sub_large else 620.0
		var sz: Vector2 = h.body.get_multiline_string_size(h.sub_text, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs)
		var hh := sz.y + 28.0
		var nfs := 24 if h.sub_large else 18
		var top := 160.0 - hh - 16.0 - (nfs - 18)
		var xf: Transform2D = (h.subs as CanvasItem).get_global_transform_with_canvas()
		var st: float = (xf * Vector2(0, top)).y
		var lines := int(round(sz.y / h.body.get_height(fs)))
		var k := "%s|%d lines" % [h.sub_text, lines]
		sub_fit[k] = minf(float(sub_fit.get(k, 9999.0)), st)

var _lab_t := 0.0
func _labels(vis: Rect2) -> void:
	_lab_t -= get_process_delta_time()
	if _lab_t > 0.0: return
	_lab_t = 0.5
	for n in get_tree().root.find_children("*", "Label", true, false) + get_tree().root.find_children("*", "Button", true, false) + get_tree().root.find_children("*", "RichTextLabel", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree(): continue
		var s: String = c.get("text") if c.get("text") != null else ""
		if s.strip_edges() == "": continue
		var gr := c.get_global_rect()
		if _scrolled(c): gr = vis
		var off := maxf(0.0, maxf(vis.position.x - gr.position.x, gr.end.x - vis.end.x))
		var key := "label:%s|%s|0" % [c.name, s]
		if not items.has(key): items[key] = {surf = "label:" + String(c.name), text = s, size = 0, first = t, n = 0, off = off, box = 0.0, w = gr.size.x}
		items[key].n += 1; items[key].off = minf(items[key].off, off)

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	f.store_line("# text264 log  t %.0f s  visible %s  large %s" % [t, get_viewport().get_visible_rect(), large])
	f.store_line("## drawn text (first s, surface, size, width, OFF/BOX px once settled)")
	var ks := items.keys(); ks.sort_custom(func(a, b): return items[a].first < items[b].first)
	for k in ks:
		var e: Dictionary = items[k]
		var fl := ""
		if e.off > 1.0: fl += " OFF %d" % int(e.off)
		if e.box > 3.0: fl += " BOX %d" % int(e.box)
		f.store_line("D\t%.1f\t%s\t%d\t%d\t%s\t%s" % [e.first, e.surf, e.size, int(e.w), fl.strip_edges(), String(e.text).replace("\n", "\\n")])
	f.store_line("## text over text of another surface: longest s, first s, px2, rects, surface, text, surface, text")
	for k in laps: if laps[k][1] > 0.25: f.store_line("L\t%.1f\t%.1f\t%d\t%s\t%s" % [laps[k][1], laps[k][2], laps[k][3], laps[k][4], String(k).replace("\n", " ")])
	f.store_line("## HUD text state")
	var sk := states.keys(); sk.sort_custom(func(a, b): return states[a] < states[b])
	for k in sk: f.store_line("S\t%.1f\t%s" % [states[k], k])
	f.store_line("## subtitle box: top of the name tag on screen (px, < 0 = cut off)")
	for k in sub_fit: f.store_line("U\t%d\t%s" % [int(sub_fit[k]), String(k).replace("\n", "\\n")])
	f.store_line("## cutscene subtitles: lines, px past the box (> 0 = cut off)")
	for k in cs_fit: f.store_line("C\t%d\t%d\t%s" % [int(cs_fit[k][0]), int(cs_fit[k][1]), String(k).replace("\n", "\\n")])
	f.close()
