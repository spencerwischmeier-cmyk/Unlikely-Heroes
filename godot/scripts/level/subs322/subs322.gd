extends RefCounted
## subs322: subtitles easy to read (`--no-subs322` = off, as before).
## - Hold: the HUD box held a line 1.2 s + 0.06 s a character, whatever the voice did: a slow line left the box
##   before the voice was done, and the rule ignored reading speed. Now it holds max(reading time, rest of the
##   voice + TAIL), reading time = max(1.2 s, characters / 15).
## - One speaker at a time: a citizen / shopkeeper / PA line (another player, not Snd's voice player) no longer
##   takes the box from a cast line that is still being said or read. It waits and shows once the box is free if
##   its own voice still has a second to go; otherwise it is dropped (the box never swaps mid-read).
## - Read before the next: when a queued cast line is about to start right after a short, fast line, Snd waits out
##   what is left of the first line's reading time (at most MAX_GAP) on its usual voice hold.
## - Wrap: a line that wraps is drawn at the narrowest width that keeps the same number of lines, so the lines come
##   out even and no word is left alone on the last line.

const I675 := preload("res://scripts/level/i675/i675.gd")
static var on := not OS.get_cmdline_user_args().has("--no-subs322")
const CPS := 15.0
const MIN_S := 1.2
const TAIL := 0.35
const MAX_GAP := 1.5
const MARGIN := 0.15     # a few frames over the reading time, so a line is never a frame short
const CAST := ["vesk", "dodger", "grudd", "gizmart", "narrator", "nana", "speaker"]

## what the HUD box shows now (real time)
static var shown_text := ""
static var shown_at := 0.0
static var shown_need := 0.0
static var shown_cast := false
static var shown_voice_end := 0.0
static var _gap_for := ""
static var pending := []     # lines waiting for the box, oldest first

static func now() -> float: return preload("res://scripts/level/f939/f939.gd").menu_sec()     # f939: a held line keeps its box

static func need(text: String) -> float: return maxf(MIN_S, text.length() / CPS)

## length of the voice that goes with this line, and whether it is on Snd's cast voice player
static func voice_of(id: String) -> Array:
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp and vp.playing and vp.stream and not (vp.stream is AudioStreamWAV) and id != "" and vp.stream.resource_path == Snd.vpath(id):
		return [maxf(0.0, vp.stream.get_length() - vp.get_playback_position()), true]
	if id != "" and Snd.has_voice(id): return [(load(Snd.vpath(id)) as AudioStream).get_length(), false]
	return [0.0, false]

## cast lines own the box: Snd's voice player and the cast's names
static func is_cast(sp: String, on_cast_player: bool) -> bool:
	return on_cast_player or CAST.has(sp)

## the box still belongs to the line it shows: its voice is still going or it has not been up long enough to read
static func busy() -> bool:
	if shown_text == "": return false
	var t := now()
	return t < shown_voice_end or t - shown_at < shown_need

static var shown_id := ""
static var shown_sp := ""
static var _left := -1.0

## who gets the box: cast lines (2) > text-only story lines (1, crew bot chatter; story_beats already waits for
## quiet before them) > citizen / PA lines (0)
static func rank(sp: String, on_cast_player: bool, voice_len: float) -> int:
	if is_cast(sp, on_cast_player): return 2
	return 1 if voice_len <= 0.0 else 0
static var shown_rank := 2

## hud._subtitle: true = keep the current line (the new one waits in `pending`, or is dropped)
## - a line outranking the one on screen goes up; a citizen / PA line it cuts off comes back after it if its voice
##   is still going; the same rank takes over too (each is paced by its own system), except citizen lines
## - a lower one (or a citizen line while another citizen line is still said / read) waits: a voiced one shows once
##   the box is free if its voice still has a second left, a text-only one shows once the box is free
static func hold_back(id: String, sp: String, text: String) -> bool:
	var v := voice_of(id)
	var t := now()
	var r := rank(sp, v[1], float(v[0]))
	if not busy() or r > shown_rank or (r == shown_rank and (r > 0 or I675.cuts_in(sp, shown_sp))):
		if busy() and shown_rank == 0 and r > 0 and shown_voice_end - t > 1.0 and shown_text != text \
				and not I675.moves_up(shown_sp, shown_text, shown_voice_end, t + maxf(float(v[0]), need(text))):      # t1095
			pending.push_front({id = shown_id, sp = shown_sp, text = shown_text, end = shown_voice_end})
		elif busy() and shown_rank == 0 and r > 0 and shown_text != text: I675.carry(shown_sp, shown_text, maxf(shown_voice_end + 0.1, shown_at + shown_need), t)      # a1085
		return false
	if r == 0 and I675.shout(sp, text, float(v[0]), t, maxf(shown_voice_end, shown_at + shown_need)): return true   # i675: a short shout that would be dropped gets its own line
	pending.append({id = id, sp = sp, text = text, end = t + (float(v[0]) if float(v[0]) > 0.0 else 8.0), text_only = float(v[0]) <= 0.0})
	if pending.size() > 6: pending.pop_front()
	return true

## hud._subtitle: a line goes up; returns how long to hold it (game seconds, like sub_t)
static func shown(id: String, sp: String, text: String) -> float:
	var v := voice_of(id)
	var vl := float(v[0])
	if _left >= 0.0: vl = _left; _left = -1.0      # a line coming back: only the rest of its voice
	shown_text = text; shown_at = now(); shown_need = need(text) + MARGIN
	shown_id = id; shown_sp = sp
	shown_cast = is_cast(sp, v[1]); shown_rank = rank(sp, v[1], float(v[0])); shown_voice_end = shown_at + vl
	pending = pending.filter(func(p): return p.text != text)
	return maxf(shown_need, vl + TAIL)

## hud._process: a waiting line goes up once the box is free (a voiced one only with a second of voice left)
static func next_pending() -> Dictionary:
	if pending.is_empty() or busy(): return {}
	while not pending.is_empty():
		var p: Dictionary = pending.pop_front()
		var left := float(p.end) - now()
		if p.get("text_only", false):
			if left > 0.0: return p
			continue
		if left < 1.0: continue
		_left = left
		return p
	return {}

## Snd voice_player.finished, before the next queued line starts: seconds to wait so the line on screen gets read
static func read_gap() -> float:
	var h = Game.hud
	if h == null or not h.subtitles or h._cut_on: return 0.0
	if shown_text == "" or _gap_for == shown_text + str(shown_at): return 0.0
	var g := shown_need - (now() - shown_at)
	if g <= 0.05: return 0.0
	_gap_for = shown_text + str(shown_at)
	return minf(g, MAX_GAP)

static func cleared() -> void:
	shown_text = ""

## cutscenes._on_started: the HUD box is cleared for the cutscene (fix135), but a cast line that is still being said
## carries on under the cutscene's opening. Its subtitle moves to the cutscene box for the rest of the voice.
static func carry(cs: Node) -> void:
	pending = []
	var vp: AudioStreamPlayer = Snd.voice_player
	if shown_text == "" or not Snd.talking() or vp.stream.resource_path != Snd.vpath(shown_id): return
	var left := vp.stream.get_length() - vp.get_playback_position()
	if left < 0.5: return
	var who: String = name_of(shown_sp, cs.SPEAKER_NAMES)
	var col: Color = cs.SPEAKER_COLORS.get(shown_sp, Color.WHITE)
	var body := shown_text.replace("[", "(").replace("]", ")")
	cs.sub_rt.text = ("[color=#%s]%s[/color]   %s" % [col.to_html(false), who, body]) if who != "" else "[i]%s[/i]" % body
	cs.sub.modulate.a = 1.0; cs.sub_t = left + TAIL
	fit_cut(cs.sub_rt, (who + "   " if who != "" else "") + body)
	carried = [cs, vp.stream.resource_path, cs.sub_rt.text]

## hud._process: a carried line whose voice the cutscene then stops goes with it
static var carried := []
static func check_carry() -> void:
	if carried.is_empty(): return
	if not is_instance_valid(carried[0]): carried = []; return   # a reload freed the cutscene box (typed assign of a freed node errors)
	var cs: Node = carried[0]
	if cs.sub_rt.text != carried[2]: carried = []; return
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp and vp.playing and vp.stream and vp.stream.resource_path == carried[1]: return
	cs.sub_t = minf(cs.sub_t, TAIL); carried = []

# ---------------------------------------------------------------- names
## the name over a line: the cutscene box's full names in both boxes, American spelling
const NAMES := {"nana": "NANA QUILL", "speaker": "BOT SPEAKER", "traveller": "TRAVELER"}
static func name_of(sp: String, table: Dictionary) -> String:
	if on and NAMES.has(sp): return NAMES[sp]
	return table.get(sp, sp.to_upper())

# ---------------------------------------------------------------- wrap
## the cutscene box: the text label narrowed (centred) to the balanced width of its "NAME   text"
static func fit_cut(rt: RichTextLabel, plain: String) -> void:
	var box: Control = rt.get_parent()
	var full := box.size.x if box.size.x > 10.0 else 1240.0
	var fs := rt.get_theme_font_size("normal_font_size")
	var bw := balanced_width(rt.get_theme_font("normal_font"), plain, full, fs)
	var m := maxf(0.0, (full - bw) * 0.5 - 4.0)
	rt.offset_left = m; rt.offset_right = -m

static var _bw := {}
## the narrowest wrap width (<= wrap) that keeps the line count
static func balanced_width(f: Font, text: String, wrap: float, fs: int) -> float:
	var key := "%s|%d|%d" % [text, fs, int(wrap)]
	if _bw.has(key): return _bw[key]
	var h := f.get_height(fs)
	var n := int(round(f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wrap, fs).y / h))
	var w := wrap
	if n > 1:
		var lo := wrap / n; var hi := wrap
		for k in 12:
			var mid := (lo + hi) * 0.5
			if int(round(f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, mid, fs).y / h)) > n: lo = mid
			else: hi = mid
		w = ceilf(hi) + 2.0
	if _bw.size() > 400: _bw.clear()
	_bw[key] = w
	return w

## greedy word wrap as the font draws it (for the table / logger)
static func wrap_lines(f: Font, text: String, wrap: float, fs: int) -> Array:
	var out := []
	var cur := ""
	for w in text.split(" ", false):
		var t := w if cur == "" else cur + " " + w
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wrap:
			out.append(cur); cur = w
		else: cur = t
	if cur != "": out.append(cur)
	return out

## 1 if a wrapped text leaves a single word alone on a line
static func lone(lines: Array) -> int:
	if lines.size() < 2: return 0
	for l in lines: if String(l).split(" ", false).size() == 1: return 1
	return 0
