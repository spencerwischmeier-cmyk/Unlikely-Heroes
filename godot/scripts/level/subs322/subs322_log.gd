extends Node
## subs322: every spoken line logged as the player sees its subtitle (`--subs322-log[=out]`, `--subs322-secs=N`
## quits after N s, `--subs322-large` = Large subtitles). Rewrites the file every 5 s (story-auto runs end by timeout).
## Per line (Snd.line_started): when its box went up (HUD box or cutscene box), how long it stayed, why it went
## (timeout / replaced by which line), its voice (cast voice player: the real stop time; other players: the clip
## length) and the reading time max(1.2 s, chars / 15). Flags:
##   LATE     box up more than 0.15 s after the voice started      MISS  never shown (subtitles on, not in a cutscene)
##   SHORT    up less than the reading time, and not because its own voice was cut at the same moment
##   OUTLAST  the box left while its voice was still going          OVER  the box swapped to another speaker while
##            this line's voice was still going (two speakers at once)

const S := preload("res://scripts/level/subs322/subs322.gd")
var out := "/tmp/subs322_log.tsv"
var secs := 0.0
var t0 := 0.0
var ev := []           # {t, id, sp, text, L, cast, vend, win:[box, open, close, why, by], ...}
var hud_cur := {}      # {text, open, e}
var cut_cur := {}
var line_cur := {}      # i675: the shout line over the box
var vp_path := ""
var vp_ev := -1
var _w := 0.0
var trace := OS.get_cmdline_user_args().has("--s322-trace")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--subs322-log="): out = a.get_slice("=", 1)
		elif a.begins_with("--subs322-secs="): secs = float(a.get_slice("=", 1))
	t0 = S.now()
	Snd.line_started.connect(_on_line)
	if OS.get_cmdline_user_args().has("--subs322-large"):
		(func(): if Game.hud: Game.hud.sub_large = true).call_deferred()
	print("[subs322] logging lines to %s" % out)

func _on_line(id: String, sp: String, text: String) -> void:
	var t := S.now() - t0
	var L := 0.0
	var cast := false
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp and vp.playing and vp.stream and not (vp.stream is AudioStreamWAV) and id != "" and vp.stream.resource_path == Snd.vpath(id):
		L = vp.stream.get_length(); cast = true
	elif id != "" and Snd.has_voice(id): L = (load(Snd.vpath(id)) as AudioStream).get_length()
	var e := {t = t, id = id, sp = sp, text = text, L = L, cast = cast, vend = t + L, win = [], cut_ctx = Game.hud != null and Game.hud._cut_on,
		subs_on = Game.hud != null and Game.hud.subtitles}
	ev.append(e)
	if cast and vp_ev >= 0: ev[vp_ev].vend = minf(ev[vp_ev].vend, t)   # the cast player moved on to this line
	if cast: vp_path = vp.stream.resource_path; vp_ev = ev.size() - 1

func _find(text: String, t: float) -> int:
	for i in range(ev.size() - 1, -1, -1):
		if ev[i].text == text and ev[i].t <= t + 0.05: return i
		if t - ev[i].t > 60.0: break
	return -1

func _process(_dt: float) -> void:
	var t := S.now() - t0
	# the cast voice player: when a line's voice really stops
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp_ev >= 0:
		var still := vp != null and vp.playing and vp.stream != null and vp.stream.resource_path == vp_path
		if not still: ev[vp_ev].vend = minf(ev[vp_ev].vend, t); vp_ev = -1
	var h = Game.hud
	if h and trace and not ev.is_empty() and t - ev[ev.size() - 1].t < 2.0:
		print("[s322-trace] %.2f %s sub_t %.2f subs %s cut %s a %.2f text '%s'" % [t, ev[ev.size() - 1].id, h.sub_t, h.subtitles, h._cut_on, h.sub_a, String(h.sub_text).left(20)])
	if h:
		var vis: String = h.sub_text if (h.sub_t > 0.0 and h.subtitles and not h._cut_on and h.sub_text != "") else ""
		hud_cur = _track("hud", hud_cur, vis, t)
		line_cur = _track("line", line_cur, S.I675.text if S.I675.alpha(S.now()) > 0.0 and h.subtitles and not h._cut_on else "", t)   # i675
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and "sub_rt" in cs and cs.sub_rt:
		var cvis := ""
		if cs.sub_t > 0.0 and cs.sub.visible and cs.sub_rt.text != "" and cs.sub.modulate.a > 0.5:
			cvis = cs.sub_rt.get_parsed_text()
		cut_cur = _track("cut", cut_cur, cvis, t)
	# a frame drawn without the newest lines on it (a slow frame right after a line is not "late")
	for i in range(ev.size() - 1, maxi(-1, ev.size() - 6), -1):
		if ev[i].win.is_empty() and (hud_cur.is_empty() or hud_cur.e != i) and (cut_cur.is_empty() or cut_cur.e != i) and t - ev[i].t < 30.0: ev[i].unshown = int(ev[i].get("unshown", 0)) + 1
	_w += _dt
	if _w > 5.0: _w = 0.0; _write()
	if secs > 0.0 and t > secs: _write(); get_tree().quit()

func _track(box: String, cur: Dictionary, vis: String, t: float) -> Dictionary:
	var key := vis
	if box == "cut" and vis != "":
		# the cutscene box shows "NAME   text": match the event by its text at the end
		for i in range(ev.size() - 1, -1, -1):
			if vis.ends_with(ev[i].text): key = ev[i].text; break
	if not cur.is_empty() and cur.text == key: return cur
	if not cur.is_empty():
		var why := "timeout" if key == "" else "replaced"
		var by := -1 if key == "" else _find(key, t)
		if cur.e >= 0: ev[cur.e].win.append([box, cur.open, t, why, by])
	if key == "": return {}
	return {text = key, open = t, e = _find(key, t)}

func _exit_tree() -> void: _write()

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	f.store_line("t\tid\tspeaker\tchars\tvoice_s\tvoice_end\tcast\tbox\tdelay\tshown_s\tneed_s\twhy\tby\tflags\ttext")
	var c := {lines = 0, LATE = 0, MISS = 0, SHORT = 0, OUTLAST = 0, OVER = 0, WAIT = 0}
	var now := S.now() - t0
	for i in ev.size():
		var e: Dictionary = ev[i]
		if now - e.t < 8.0: continue       # still playing out
		if e.win.is_empty() and (hud_cur.get("e", -1) == i or cut_cur.get("e", -1) == i): continue       # a11y500: on screen right now (an 11 s PA at the end of a run read as MISS)
		c.lines += 1
		var need := S.need(e.text)
		var flags := []
		var box := "-"; var delay := -1.0; var shown := 0.0; var why := "-"; var by := ""
		if e.win.is_empty():
			var cut_at_once: bool = e.L > 0.0 and e.vend - e.t < 0.3     # its voice was cut the moment it began (stack219 bark cut)
			if e.subs_on and not e.cut_ctx and not cut_at_once: flags.append("MISS")
		else:
			var w: Array = e.win[0]
			box = w[0]; delay = w[1] - e.t
			for ww in e.win: shown += ww[2] - ww[1]
			var last: Array = e.win[e.win.size() - 1]
			why = last[3]
			if last[4] >= 0: by = "%s:%s" % [ev[last[4]].sp, ev[last[4]].id]
			if delay > 0.15 and int(e.get("unshown", 0)) > 0: flags.append("LATE" if e.L > 0.0 else "WAIT")   # (WAIT: a text-only line waited for the box)
			var close: float = last[2]
			var voice_cut: bool = e.L > 0.0 and e.vend < e.t + e.L - 0.15 and absf(e.vend - close) < 0.3
			if shown < need - 0.1 and not voice_cut: flags.append("SHORT")
			if why == "timeout" and close < e.vend - 0.15: flags.append("OUTLAST")
			if why == "replaced" and e.vend > close + 0.15 and not voice_cut: flags.append("OVER")
		for fl in flags: c[fl] += 1
		f.store_line("%.2f\t%s\t%s\t%d\t%.2f\t%.2f\t%s\t%s\t%.2f\t%.2f\t%.2f\t%s\t%s\t%s\t%s" % [e.t, e.id, e.sp, e.text.length(), e.L, e.vend - e.t, "cast" if e.cast else ("world" if e.L > 0.0 else "text"),
			box, delay, shown, need, why, by, ",".join(flags), e.text])
	f.store_line("# %s" % JSON.stringify(c))
	f.close()
	print("[subs322] %s" % JSON.stringify(c))
