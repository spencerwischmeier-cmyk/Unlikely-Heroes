extends Node
## pad496: PS5 pad, round 2: menus, rumble and button pictures. `--no-pad496` = off. PC tier only (mouse, keys and touch
## are unchanged). Probe: pad496_probe.gd (`--pad496-probe`). Rumble log: `--pad496-log=<tsv>`. What it does:
##  - SHOP / BENCH  Cross always buys and Circle always leaves, whatever JUMP and DASH are bound to (with the two swapped,
##           Cross closed the shop instead of buying). RE-TOOL moves to Square if MELEE sits on Cross or Circle. The stick
##           moves one row a push (the move keys and the menu keys share the stick and trip at different tilts). A held
##           stick or d-pad steps on, on the bench too. Gizmart's list wraps round like every other menu list.
##  - FOCUS  if the focused button goes away under a pad, the focus comes back by itself.
##  - RUMBLE a shake is felt at the strength of what is on screen: it is placed at the effect that made it (rumble424 only
##           knew explosions drawn before the shake in the same frame, and took all others as full size at Vesk's feet).
##           Something small that is off screen and more than CLOSE away gives none. Big hits (BIG: boss slams, big blasts) are
##           full size wherever they are, as the view's shake is. A picked up repair cell or ammo box gives a light tick.
##  - GLYPHS with a PlayStation pad in hand, a button named in a card, banner, objective or menu hint is drawn as its
##           picture instead of the words CROSS / SQUARE / D-PAD UP / L1. A prompt whose button was rebound to the d-pad
##           shows the d-pad picture (it said "DPAD_LEFT   SWING").
const O610 := preload("res://scripts/level/o610/o610.gd")
const Device := preload("res://scripts/device.gd")
const Pad := preload("res://scripts/pad.gd")
const P501 := preload("res://scripts/level/pad501/pad501.gd")     # actions on the d-pad
const P497 := preload("res://scripts/level/pad497/pad497.gd")     # keyboard and mouse
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad496") and Device.tier() == "pc"

# ---------------------------------------------------------------- shop and bench buttons
static func _on_pad() -> bool:
	return ON and Pad.using

static func _hit(a: String) -> bool:
	return Input.is_action_just_pressed(a)

## leave the shop / bench (`old` = the rule for keys, mouse and touch)
static func back(old: bool) -> bool:
	if not _on_pad(): return P497.back(old) if ON else old
	return _hit("pause") or _hit("ui_cancel") or (_hit("interact") and not _hit("ui_accept") and not P501.step())

## buy the focused thing
static func buy(old: bool) -> bool:
	if not _on_pad(): return P497.buy(old) if ON else old
	return (_hit("ui_accept") or (_hit("fire") and Pad.code("fire") != Pad.code(tool_row()) and not P501.step())) and not _hit("ui_cancel")

## the row whose button re-tools: MELEE, or whatever sits on Square while MELEE is on Cross or Circle
static func tool_row() -> String:
	if not Pad.code("melee") in ["b:0", "b:1"] + (P501.DPAD if P501.ON else []): return "melee"
	if P501.tool_row() != "": return P501.tool_row()
	for r in Pad.rows(): if Pad.code(r) == "b:2": return r
	return "melee"

static func tool(old: bool) -> bool:
	if not _on_pad(): return P497.tool(old) if ON else old
	return _hit(tool_row()) if tool_row() != "melee" else old

## the button to name for a bench action
static func key(action: String) -> String:
	if not _on_pad(): return action
	return { "melee": tool_row(), "fire": "ui_accept", "dash": "ui_cancel" }.get(action, action)

## the shop's own row stepping is for the keys: on a pad the focus already moves by itself
static func steps(old: bool) -> bool:
	return old and not _on_pad()

static var _rep := ""         # the menu direction a held stick / d-pad steps this frame
## bench: one step for a push, then on while it is held
static func nav(move: String, ui: String, old: bool) -> bool:
	if not _on_pad(): return old
	return _hit(ui) or _rep == ui

# ---------------------------------------------------------------- rumble (rumble424.gd, shake430.gd)
const R424 := "res://scripts/level/rumble424/rumble424.gd"
const PAIR_US := 2000        # shake430's rule: an effect within 2 ms of a shake is where it happened
const CLOSE := 10.0          # m: felt this near even when the camera looks away
const BIG := 1.2             # shake430's big moments
static var _q: Array = []    # [usec, n, distance rumble424 knew (-1 none)]
static var _log: FileAccess = null

static func shake(n: float, old_d: float) -> void:
	_q.append([Time.get_ticks_usec(), n, old_d])
	if _q.size() > 64: _q.pop_front()

static func seen(at: Vector3) -> bool:
	var vp := Game.main.get_viewport() if Game.main and is_instance_valid(Game.main) else null
	var c := vp.get_camera_3d() if vp else null
	return c == null or c.is_position_in_frustum(at) or c.is_position_in_frustum(at + Vector3.UP)

## shake430.resolve, once a frame: `places` = [[usec, position], ...] of the frame's effects
static func flush(places: Array) -> void:
	if _q.is_empty(): return
	var R: Script = load(R424)
	var p = Game.player
	var best := 0.0
	for q in _q:
		var n: float = q[1]
		var d := -1.0
		var at := Vector3.ZERO
		if p and is_instance_valid(p):
			for e in places:
				if absi(int(e[0]) - int(q[0])) > PAIR_US: continue
				var dd: float = (e[1] as Vector3).distance_to((p as Node3D).global_position)
				if d < 0.0 or dd < d: d = dd; at = e[1]
		var s := felt(n, d, d < 0.0 or seen(at))
		if _log:
			_log.store_line("%.3f\t%.2f\t%.1f\t%.1f\t%d\t%.2f\t%.2f" % [R.now(), n, float(q[2]), d, int(d < 0.0 or seen(at)), n * R.falloff(float(q[2])), s]); _log.flush()
		best = maxf(best, s)
	_q.clear()
	if best >= 0.2: R.shake_out(best)

## how strong a shake of size n, d metres off (-1 = Vesk's own), feels
static func felt(n: float, d: float, on_screen: bool) -> float:
	if d < 0.0 or n >= BIG: return n          # (the view shakes in full too)
	if not on_screen and d > CLOSE: return 0.0
	return n * load(R424).falloff(d)

func _picked(kinds_ammo: bool) -> void:
	var c = Game.combat
	var p = Game.player
	if c == null or p == null: return
	for k in c.pickups:       # (still listed while it is being collected; refills at a checkpoint or the shop have none near)
		if k.kind == "nut" or (k.kind == "ammo") != kinds_ammo or not is_instance_valid(k.node): continue
		if (k.node as Node3D).global_position.distance_to(p.global_position) < 3.0:
			Pad.rumble(0.28, 0.0, 0.06); return

# ---------------------------------------------------------------- button pictures in text
const WORDS := { "CROSS": "A", "CIRCLE": "B", "SQUARE": "X", "TRIANGLE": "Y", "D-PAD UP": "UP", "D-PAD DOWN": "DOWN", "D-PAD LEFT": "LEFT", "D-PAD RIGHT": "RIGHT",
	"L1": "L1", "R1": "R1", "L2": "L2", "R2": "R2", "L3": "L3", "R3": "R3" }
const COL := { "A": Color(0.55, 0.7, 1.0), "B": Color(1.0, 0.42, 0.45), "X": Color(1.0, 0.55, 0.85), "Y": Color(0.35, 0.9, 0.75) }
static var live := false                 # a PlayStation pad, or the keyboard, is in hand (set once a frame)
static var keys := false                 # ... the keyboard
static var _gen := 0                     # o610: how often the device or the bindings changed
static var _re: RegEx = null
static var _paras := {}                  # (emptied when the device or the bindings change) "size|width|font|text" -> TextParagraph or null (no button in it)

static func _para(f: Font, s: String, size: int, width := -1.0) -> TextParagraph:
	if not live or s.length() < (6 if keys else 4): return null        # (a bare "L1" is a keycap's own label)
	var k := "%d|%d|%d|%s" % [size, int(width), f.get_instance_id(), s]
	if _paras.has(k): return _paras[k]
	if _paras.size() > 256: _paras.clear()
	if _re == null: _re = RegEx.create_from_string("\\b(CROSS|CIRCLE|SQUARE|TRIANGLE|D-PAD (?:UP|DOWN|LEFT|RIGHT)|[LR][123])\\b")
	var hits := []             # [start, end, picture]
	if keys: hits = P497.spans(s).map(func(h): return [h[0], h[1], "K:" + h[2]])
	else: hits = _re.search_all(s).map(func(h): return [h.get_start(), h.get_end(), WORDS[h.get_string()]])
	var tp: TextParagraph = null
	if not hits.is_empty():
		tp = TextParagraph.new()
		tp.width = width
		var at := 0
		for i in hits.size():
			var h: Array = hits[i]
			if h[0] > at: tp.add_string(s.substr(at, h[0] - at), f, size)
			var g: String = h[2]
			tp.add_object([i, g], Vector2(_gw(g, size), size), INLINE_ALIGNMENT_CENTER, 1)
			at = h[1]
		if at < s.length(): tp.add_string(s.substr(at), f, size)
	_paras[k] = tp
	return tp

static func _cap_w(g: String, h: float) -> float:
	return maxf(h * 1.05, load("res://scripts/ui/hud_draw.gd").head_font().get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(h * 0.68))).x + h * 0.42)

static func _gw(g: String, size: int) -> float:
	if g.begins_with("K:"): return _cap_w(g.substr(2), size * 1.22) + size * 0.08
	return size * (1.7 if g.length() == 2 and g != "UP" else 1.35)

## does this text show a button picture now?
static func rich(f: Font, s: String, size: int) -> bool:
	return live and _para(f, s, size) != null

## a text's width as drawn
static func width(f: Font, s: String, size: int) -> float:
	var p := _para(f, s, size)
	return p.get_line_width(0) if p else f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## a wrapped text's height as drawn
static func height(f: Font, s: String, size: int, wrap: float) -> float:
	var p := _para(f, s, size, wrap)
	return p.get_line_count() * f.get_height(size) if p else f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, wrap, size).y

## a11y496's even wrap, wide enough that the button pictures don't push a word onto one more line
static func even(f: Font, s: String, wrap: float, size: int) -> float:
	var w: float = preload("res://scripts/level/a11y496/a11y496.gd").even(f, s, wrap, size)
	var p := _para(f, s, size, wrap)
	if p == null: return w
	while w < wrap and _para(f, s, size, w).get_line_count() > p.get_line_count(): w += 12.0
	return minf(w, wrap)

## text from `pos` (first baseline), wrapped to `wrap` px (-1 = one line); false = nothing drawn, there is no button in it
static func draw(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int, col: Color, outline := 0, ink := Color.BLACK, wrap := -1.0, max_lines := -1, align := 0, line_h := 0.0) -> bool:
	var p := _para(f, s, size, wrap)
	if p == null: return false
	if line_h <= 0.0: line_h = f.get_height(size)
	var n := p.get_line_count() if max_lines < 0 else mini(max_lines, p.get_line_count())
	for i in n:
		var x := pos.x
		if align > 0: x += (maxf(wrap, 0.0) - p.get_line_width(i)) * 0.5 * align      # 1 centered, 2 right
		var y := pos.y + i * line_h                                   # this line's baseline
		var top := Vector2(x, y - p.get_line_ascent(i))
		if outline > 0: p.draw_line_outline(ci.get_canvas_item(), top, i, outline, ink)
		p.draw_line(ci.get_canvas_item(), top, i, col)
		for o in p.get_line_objects(i):
			var r := p.get_line_object_rect(i, o)
			_glyph(ci, Vector2(x + r.position.x + r.size.x * 0.5, y - size * 0.34), o[1], size * 1.22, col.a)
	return true

## one button, `h` px tall (hud_draw.gd's keycap pictures at text size; no draw transform, so it works inside a scaled page)
static func _glyph(ci: CanvasItem, c: Vector2, g: String, h: float, a: float) -> void:
	var HD: Script = load("res://scripts/ui/hud_draw.gd")
	var ink := Color(HD.INK, a)
	var dark := Color(0.12, 0.14, 0.2, a)
	var r := h * 0.5
	var kb := g.begins_with("K:")
	if kb or (g.length() == 2 and g != "UP"):
		if kb: g = g.substr(2)
		var f: Font = HD.head_font()
		var bw := _cap_w(g, h) if kb else h * 1.24
		var box := Rect2(c - Vector2(bw * 0.5, r * 0.92), Vector2(bw, h * 0.92))
		ci.draw_colored_polygon(HD.rrect(box, h * 0.24), ink)
		ci.draw_colored_polygon(HD.rrect(box.grow(-h * 0.06), h * 0.2), Color(0.96, 0.97, 1.0, a))
		var fs := maxi(8, int(h * 0.68))
		var w := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), g, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.08, 0.1, 0.18, a))
		return
	ci.draw_circle(c, r, ink, true, -1, true)
	ci.draw_circle(c, r * 0.87, dark, true, -1, true)
	var lw := maxf(1.6, r * 0.2)
	if COL.has(g):
		var k := Color(COL[g], a)
		var q := r * 0.4
		match g:
			"A":
				ci.draw_line(c - Vector2(q, q), c + Vector2(q, q), k, lw, true)
				ci.draw_line(c + Vector2(q, -q), c + Vector2(-q, q), k, lw, true)
			"B": ci.draw_arc(c, r * 0.46, 0, TAU, 24, k, lw, true)
			"X": ci.draw_rect(Rect2(c - Vector2(q, q), Vector2(q, q) * 2.0), k, false, lw, true)
			"Y": ci.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.52), c + Vector2(r * 0.5, r * 0.34), c + Vector2(-r * 0.5, r * 0.34), c + Vector2(0, -r * 0.52)]), k, lw, true)
		return
	var arms := { "UP": Vector2(0, -1), "DOWN": Vector2(0, 1), "LEFT": Vector2(-1, 0), "RIGHT": Vector2(1, 0) }
	var b := r * 0.25
	var grey := Color(0.55, 0.6, 0.7, a)
	ci.draw_rect(Rect2(c - Vector2(b, b), Vector2(b, b) * 2.0), grey, true)
	for d in arms:
		ci.draw_rect(Rect2(c + arms[d] * b * 1.9 - Vector2(b, b), Vector2(b, b) * 2.0), Color(1.0, 0.85, 0.35, a) if d == g else grey, true)

## a small keycap for a corner (hud.gd weapon strip)
static func small_cap(ci: CanvasItem, c: Vector2, g: String, a: float, h := 16.0) -> void:
	_glyph(ci, c, "K:" + g, h, a)

## hud.gd's prompt: how long its button name may be, and how wide its keycap is
static func prompt_len(pad: bool) -> int:
	return 11 if ON and pad else 6
static func cap_w(k: String, pad: bool, w: float) -> float:
	return 34.0 if ON and pad and k.begins_with("DPAD_") else w

# ---------------------------------------------------------------- the node: hold, focus, ring, menu hints
const FIRST := 0.4
const EVERY := 0.17          # s between held steps on the bench
const LOST := 0.12           # s without a focused button before it is put back
var M: Node
var G: Node
var _dir := ""
var _t := 0.0
var _gone := 0.0
var _last_focus := 0         # instance id
var _ring := ""
var _combat := 0             # instance id of the combat node that is hooked up

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100

## which button pictures to draw (each frame, and by pad498 in the frame of a swap)
static func refresh() -> void:
	var was := [live, keys]
	keys = P497.ON and not Pad.using
	live = keys or (Pad.using and Pad.ps())
	if P497.changed() or was != [live, keys]: _paras.clear(); _gen += 1

func _process(_d: float) -> void:
	var dt := minf(get_process_delta_time() / maxf(Engine.time_scale, 0.01), 0.05)
	refresh()
	if M == null or not is_instance_valid(M): M = get_tree().root.find_child("Menus", true, false)
	if G == null or not is_instance_valid(G): G = get_tree().root.find_child("Gizmart", true, false)
	var c = Game.combat
	if c and is_instance_valid(c) and c.get_instance_id() != _combat:
		_combat = c.get_instance_id()
		c.hull_changed.connect(func(_h, healed): if healed: _picked(false))
		c.ammo_changed.connect(func(_i, _a, _m): _picked(true))
	_hold(dt)
	_rows()
	_focus(dt)
	_hints()

func _bench() -> Control:
	return G.bench if G != null and int(G.open_i) >= 0 and G.bench and G.bench.visible else null

func _hold(dt: float) -> void:
	_rep = ""
	var b := _bench()
	var now := ""
	if b and Pad.using:
		for a in ["ui_up", "ui_down", "ui_left", "ui_right"]: if Input.is_action_pressed(a): now = a; break
	if now != _dir: _dir = now; _t = 0.0; return
	if now == "": return
	_t += dt
	if _t < FIRST: return
	_t -= EVERY
	var stuck: bool = (now == "ui_up" and b.row == 4) or (now == "ui_down" and b.row == 0) or (b.row < 4 and ((now == "ui_left" and b.col == 0) or (now == "ui_right" and b.col == 2) or (b.row == 0 and now in ["ui_left", "ui_right"])))
	if not stuck: _rep = now

## Gizmart's list wraps like the menus' lists
func _rows() -> void:
	if G == null or int(G.open_i) < 0 or G.rows.is_empty(): _ring = ""; return
	var a: Button = G.rows[0].button
	var z: Button = G.rows[-1].button
	var k := "%d|%d" % [a.get_instance_id(), z.get_instance_id()]
	if k == _ring or a == z or not a.is_inside_tree(): return
	_ring = k
	a.focus_neighbor_top = a.get_path_to(z); z.focus_neighbor_bottom = z.get_path_to(a)

## a pad has no pointer to click with: put a lost focus back
func _focus(dt: float) -> void:
	var st: String = str(M.state) if M else ""
	var shop: bool = G != null and int(G.open_i) >= 0 and _bench() == null
	if not Pad.using or (st == "" and not shop) or (M and not M.listening.is_empty()): _gone = 0.0; _last_focus = 0; return
	var f := get_viewport().gui_get_focus_owner()
	if f and f.is_visible_in_tree(): _last_focus = f.get_instance_id(); _gone = 0.0; return
	_gone += dt
	if _gone < LOST: return
	_gone = 0.0
	var was := instance_from_id(_last_focus) as Control if _last_focus != 0 else null
	if was and was.is_inside_tree() and _can(was): was.grab_focus(); return
	var first := _first(G.panel if shop else M)
	if first: first.grab_focus()

static func _can(c: Control) -> bool:
	return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled)

static func _first(n: Node) -> Control:
	if n is Control and _can(n): return n
	for c in n.get_children():
		var r := _first(c)
		if r: return r
	return null

## the hint lines under the menus are Labels: theirs is drawn here when it names a button
var _seen := {}                        # hint label id -> [_gen, its text, its visible_ratio (-1: never had a button in it)]
func _hints() -> void:
	if M == null: return
	for l in [M.title_hint, M.moves_hint, M.progress_hint, M.settings_keys]:
		if l == null or not is_instance_valid(l): continue
		var id: int = l.get_instance_id()
		if O610.ON:      # o610: whether a button is named in it hangs on its words and the device alone
			var was: Array = _seen.get(id, [])
			if was and was[0] == _gen and was[1] == l.text and (was[2] < 0.0 or l.visible_ratio == was[2]):
				if O610.CHECK: O610.count("hints", rich(l.get_theme_font("font"), l.text, l.get_theme_font_size("font_size")) == (was[2] == 0.0))
				continue
		var f: Font = l.get_theme_font("font")
		var on := rich(f, l.text, l.get_theme_font_size("font_size"))
		if on and not l.has_meta("pad496"):
			l.set_meta("pad496", true); l.draw.connect(_draw_hint.bind(l))
		_seen[id] = [_gen, l.text, -1.0 if not l.has_meta("pad496") else (0.0 if on else 1.0)]
		if not l.has_meta("pad496"): continue
		var vr := 0.0 if on else 1.0
		if l.visible_ratio != vr: l.visible_ratio = vr; l.queue_redraw()

static func _draw_hint(l: Label) -> void:
	if l.visible_ratio > 0.0: return
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lh := float(l.get_line_height() + l.get_theme_constant("line_spacing"))
	var wrap := l.size.x
	var p := _para(f, l.text, fs, wrap)
	if p == null: return
	var h := lh * p.get_line_count()
	var y := 0.0
	if l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER: y = (l.size.y - h) * 0.5
	elif l.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM: y = l.size.y - h
	draw(l, f, Vector2(0, y + f.get_ascent(fs)), l.text, fs, l.get_theme_color("font_color"), l.get_theme_constant("outline_size"), l.get_theme_color("font_outline_color"), wrap, -1, { HORIZONTAL_ALIGNMENT_CENTER: 1, HORIZONTAL_ALIGNMENT_RIGHT: 2 }.get(l.horizontal_alignment, 0), lh)
