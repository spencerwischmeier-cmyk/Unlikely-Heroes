extends Node
## ui56 (`--no-ui56` turns it all off): menu and title polish in the HUD style, layered on top of menus.gd.
##   - title: the camera cranes down from high over Skyharbor then keeps its slow orbit (with a gentle sway); the
##     logo animates in (UNLIKELY stretches in, HEROES slams down with a shock ring, glow pulse behind it), the
##     buttons slide in one after another, cinematic bars retreat, a vignette, light shafts and drifting sparks
##     sit over the scene. On a phone (touch) the title is re-laid out: logo left / buttons right in landscape,
##     stacked and scaled up in portrait, so the buttons are thumb-sized.
##   - pause: the buttons pop in one after another; settings / moves / progress pages fade in.
##   - every button squishes when pressed and bounces back (mouse, touch, pad A / Enter alike).
##   - knockout: a "KNOCKED OUT" banner and red edge pulse ride over knockout.gd's fade to black.
## Only existing sounds are used (ui_select / ui_move / pause_in). Debug: `--ui56-ko` plays the knockout banner
## after a moment, `--ui56-ko-hold` freezes it at full strength (for stills).

const HD := preload("res://scripts/ui/hud_draw.gd")
const T570 := preload("res://scripts/level/title570/title570.gd")       # softer light shafts, a shade that does not band
const GOLD := Color(1.0, 0.82, 0.3)
const CYAN := Color(0.45, 0.95, 1.0)
static var on: bool = not OS.get_cmdline_user_args().has("--no-ui56")

var menus: Node
var fx: Control
var ko: Control
var ko_t0 := -100.0
var ko_hold := false
var title_t0 := -1.0
var slam_t := -1.0
var prev_state := ""
var glow_tex: GradientTexture2D
var vig_tex: GradientTexture2D
var logo_c := Vector2(300, 230)
var _laid := false
var _seen := {}

func _ready() -> void:
	if not on:
		set_process(false); return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	ko_hold = args.has("--ui56-ko-hold")
	var kl := CanvasLayer.new(); kl.layer = 91; add_child(kl)
	ko = Control.new(); ko.set_anchors_preset(Control.PRESET_FULL_RECT); ko.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ko.visible = false; ko.draw.connect(_draw_ko); kl.add_child(ko)
	Game.player_downed.connect(_ko_start)
	Game.cutscene_started.connect(func(_id): if ko.visible and preload("res://scripts/level/f885/f885.gd").ON: ko_t0 = minf(ko_t0, _rt() - 1.3))     # f885: the banner goes before the scene shows
	if args.has("--ui56-ko") or ko_hold: get_tree().create_timer(1.0, true).timeout.connect(_ko_start)
	get_viewport().size_changed.connect(func(): _laid = false)

func _rt() -> float:
	return Time.get_ticks_msec() / 1000.0

func _find_menus() -> void:
	for c in get_parent().get_children():
		var s: Script = c.get_script()
		if s and s.resource_path.ends_with("systems/menus.gd"): menus = c; return

func _process(_dt: float) -> void:
	if menus == null:
		_find_menus()
		if menus == null: return
	var st: String = menus.state
	if st == "title":
		if title_t0 < 0.0: _title_in()
		if not _laid: _layout_title()
		fx.visible = menus.title_root.visible
		if fx.visible: fx.queue_redraw()
		_camera()
	if st != prev_state:
		if st == "pause" and prev_state == "": _stagger(menus.pause_buttons.get_children(), 0.03)
		if st in ["settings", "moves", "progress"]: _fade_in(st)
		prev_state = st
	for b in menus.all_buttons:
		if not _seen.has(b.get_instance_id()): _wire(b)
	if ko.visible: ko.queue_redraw()

# ---------------------------------------------------------------- buttons
func _wire(b: Button) -> void:
	_seen[b.get_instance_id()] = true
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.965, 0.93), 0.06))
	b.button_up.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

func _stagger(list: Array, gap: float, delay := 0.0) -> void:
	var i := 0
	for n in list:
		var c := n as Control
		if c == null: continue
		c.pivot_offset = Vector2(0, c.size.y * 0.5)
		c.modulate.a = 0.0; c.scale = Vector2(0.9, 1.0)
		var tw := c.create_tween().set_parallel()
		tw.tween_property(c, "modulate:a", 1.0, 0.2).set_delay(delay + gap * i)
		tw.tween_property(c, "scale", Vector2.ONE, 0.32).set_delay(delay + gap * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1

func _fade_in(st: String) -> void:
	var root: Control = menus.get(st + "_root")
	if root == null: return
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.16)

# ---------------------------------------------------------------- title
func _radial(inner: Color, outer: Color, r: float) -> GradientTexture2D:
	var g := Gradient.new(); g.set_color(0, inner); g.set_color(1, outer)
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(0.5, 0.5 + r); t.width = 128; t.height = 128
	return t

func _title_in() -> void:
	title_t0 = _rt()
	var root: Control = menus.title_root
	glow_tex = _radial(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.5)
	vig_tex = _radial(Color(0, 0.02, 0.06, 0.0), Color(0, 0.02, 0.06, 0.62), 0.72)
	var v := TextureRect.new(); v.texture = vig_tex; v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.stretch_mode = TextureRect.STRETCH_SCALE; v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if T570.on(): T570.shade(v, Color(0, 0.02, 0.06, 0.62), 0.72)
	root.add_child(v); root.move_child(v, 0)
	fx = Control.new(); fx.set_anchors_preset(Control.PRESET_FULL_RECT); fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_title); root.add_child(fx); root.move_child(fx, 1)
	var tv: Control = menus.title_buttons.get_parent()
	var l1: Control = tv.get_child(0); var l2: Control = tv.get_child(1); var l3: Control = tv.get_child(2)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # (the logo's size is known once it is laid out)
	var w2: float = menus.font.get_string_size("HEROES", HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
	l1.pivot_offset = Vector2(0, l1.size.y * 0.5); l2.pivot_offset = Vector2(w2 * 0.5, l2.size.y * 0.5)
	l1.modulate.a = 0.0; l1.scale = Vector2(1.7, 1.0)
	l2.modulate.a = 0.0; l2.scale = Vector2(1.6, 1.6)
	l3.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(l1, "modulate:a", 1.0, 0.3).set_delay(0.15)
	tw.tween_property(l1, "scale", Vector2.ONE, 0.4).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l2, "modulate:a", 1.0, 0.12).set_delay(0.5)
	tw.tween_property(l2, "scale", Vector2.ONE, 0.34).set_delay(0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l3, "modulate:a", 1.0, 0.5).set_delay(1.0)
	get_tree().create_timer(0.84, true).timeout.connect(func():
		slam_t = _rt(); Snd.play("ui_select", -8, 0.0, 0.0))
	_stagger(menus.title_buttons.get_children(), 0.09, 1.0)
	for n in [menus.title_info, menus.title_hint]:
		if n == null: continue
		n.modulate.a = 0.0
		n.create_tween().tween_property(n, "modulate:a", 1.0, 0.5).set_delay(1.6)

## Phones: thumb-sized buttons, and a layout that suits the screen (logo left / buttons right in landscape, stacked in portrait).
func _layout_title() -> void:
	_laid = true
	var tv: Control = menus.title_buttons.get_parent()
	var vs := get_viewport().get_visible_rect().size
	logo_c = Vector2(vs.x * 0.06 + 180.0, vs.y * 0.12 + 150.0)
	if not preload("res://scripts/device.gd").touch(): return
	var win := Vector2(get_window().size)
	var k := minf(win.x / 1600.0, win.y / 900.0)
	var s := clampf(46.0 / (62.0 * k), 1.0, 2.8)
	var bx: Control = menus.title_buttons
	if bx.get_parent() != menus.title_root:
		bx.get_parent().remove_child(bx); menus.title_root.add_child(bx)
	bx.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bx.pivot_offset = Vector2.ZERO; bx.scale = Vector2.ONE * s
	bx.size = Vector2(460, 0)
	var port := vs.y > vs.x
	var hint: Label = menus.title_hint
	if port:
		var ts := 2.2
		tv.anchor_left = 0.05; tv.anchor_right = 0.05 + 1500.0 / vs.x / ts * 0.9; tv.anchor_top = 0.04; tv.anchor_bottom = 0.5
		tv.pivot_offset = Vector2.ZERO; tv.scale = Vector2.ONE * ts
		(menus.title_root.get_child(2) as Control).anchor_right = 1.0   # (the left-hand shade, whole width)
		logo_c = Vector2(vs.x * 0.05 + 170.0 * ts, vs.y * 0.04 + 150.0 * ts)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		bx.position = Vector2((vs.x - 460.0 * s) * 0.5, vs.y * 0.04 + tv.get_combined_minimum_size().y * ts + 70.0)
		hint.anchor_left = 0.05; hint.anchor_right = 0.5; hint.anchor_top = 0.9; hint.anchor_bottom = 0.97
		hint.pivot_offset = Vector2.ZERO; hint.scale = Vector2.ONE * 2.0; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		tv.anchor_left = 0.05; tv.anchor_right = 0.5
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var bh := bx.get_combined_minimum_size().y * s
		bx.position = Vector2(vs.x * 0.52, maxf(20.0, (vs.y - bh) * 0.5))
		hint.anchor_left = 0.05; hint.anchor_right = 0.55

func _camera() -> void:
	var cam: Camera3D = menus.title_cam
	if cam == null: return
	var ct: float = menus.cam_t
	var e := clampf(ct / 5.5, 0.0, 1.0)
	var ez := 1.0 - pow(1.0 - e, 3.0)
	var a := ct * 0.05 + 2.4
	var rad := 52.0 + 64.0 * (1.0 - ez) + sin(ct * 0.11) * 3.0
	var h := 24.0 + sin(ct * 0.2) * 2.0 + 44.0 * (1.0 - ez)
	cam.global_position = Vector3(sin(a) * rad, h, 34.0 + cos(a) * rad)
	cam.look_at(Vector3(4, 8 + 8.0 * (1.0 - ez), 6))
	cam.rotate_object_local(Vector3(0, 0, 1), sin(ct * 0.17) * 0.014)
	cam.fov = 60.0 + 14.0 * (1.0 - ez) + sin(ct * 0.13) * 1.2

func _draw_title() -> void:
	var sz := fx.size
	var t := _rt() - title_t0
	# light shafts from the top right, drifting
	for i in 4:
		var x := sz.x * (0.55 + 0.13 * i) + sin(t * 0.15 + i * 1.7) * 60.0
		var w := 80.0 + 34.0 * i
		var al := (0.035 + 0.02 * sin(t * 0.4 + i * 2.1)) * clampf(t / 2.0, 0.0, 1.0)
		if T570.on(): T570.shaft(fx, x, w, sz.y, sz.y * 0.55, Color(1, 0.95, 0.8, al)); continue
		fx.draw_colored_polygon(PackedVector2Array([Vector2(x, -10), Vector2(x + w, -10), Vector2(x + w - sz.y * 0.55, sz.y), Vector2(x - sz.y * 0.55, sz.y)]), Color(1, 0.95, 0.8, al))
	# warm glow behind the logo
	var pulse := 0.16 + 0.05 * sin(t * 1.6)
	var gr := 330.0
	fx.draw_texture_rect(glow_tex, Rect2(logo_c - Vector2(gr, gr * 0.75), Vector2(gr, gr * 0.75) * 2.0), false, Color(1.0, 0.7, 0.25, pulse * clampf((t - 0.5) / 0.6, 0.0, 1.0)))
	# shock ring when HEROES lands
	if slam_t > 0.0:
		var q := (_rt() - slam_t) / 0.55
		if q < 1.0:
			fx.draw_arc(logo_c + Vector2(0, 40), 60.0 + 380.0 * q, 0, TAU, 64, Color(1, 0.85, 0.4, 0.5 * (1.0 - q)), 6.0 * (1.0 - q) + 1.0, true)
	# drifting sparks (sprockets and flecks of light)
	for i in 30:
		var sd := float(i) * 12.9898
		var fr := fposmod(sin(sd) * 43758.5453, 1.0)
		var fr2 := fposmod(sin(sd * 1.7) * 21345.123, 1.0)
		var sp := 14.0 + fr * 22.0
		var x2 := fposmod(fr2 * sz.x + sin(t * 0.4 + sd) * 24.0, sz.x)
		var y2 := fposmod(sz.y * fr - t * sp, sz.y)
		var tw := 0.5 + 0.5 * sin(t * (1.2 + fr) + sd)
		var col := GOLD if i % 3 == 0 else CYAN
		fx.draw_circle(Vector2(x2, y2), 1.5 + 2.5 * fr2, Color(col, (0.12 + 0.3 * tw) * clampf(t / 1.5, 0.0, 1.0)))
	# cinematic bars retreat
	var bar := sz.y * 0.12 * (1.0 - clampf(t / 2.4, 0.0, 1.0)) ** 2.0
	if bar > 0.5:
		fx.draw_rect(Rect2(0, 0, sz.x, bar), Color(0, 0, 0, 1)); fx.draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color(0, 0, 0, 1))

# ---------------------------------------------------------------- knockout
func _ko_start() -> void:
	if preload("res://scripts/level/f886/f886.gd").scene(): return   # f886
	ko_t0 = _rt(); ko.visible = true

func _draw_ko() -> void:
	var t := _rt() - ko_t0
	var sz := ko.size
	var a := 1.0
	if not ko_hold:
		a = clampf(t / 0.25, 0.0, 1.0) * clampf((1.7 - t) / 0.4, 0.0, 1.0)
		if t > 1.75: ko.visible = false; return
	else: t = 1.0
	# red edge pulse
	var e := a * (0.5 + 0.12 * sin(t * 9.0))
	var th := 120.0
	for i in 8:
		var f := 1.0 - i / 8.0
		var c := Color(1.0, 0.18, 0.12, 0.09 * e * f)
		ko.draw_rect(Rect2(0, i * th / 8, sz.x, th / 8), c); ko.draw_rect(Rect2(0, sz.y - (i + 1) * th / 8, sz.x, th / 8), c)
		ko.draw_rect(Rect2(i * th / 8, 0, th / 8, sz.y), c); ko.draw_rect(Rect2(sz.x - (i + 1) * th / 8, 0, th / 8, sz.y), c)
	# banner: slams in from big, then holds
	var pop := 1.0 + 0.7 * pow(1.0 - clampf(t / 0.3, 0.0, 1.0), 2.0)
	var c := sz * 0.5 + Vector2(0, -20)
	ko.draw_set_transform(c, 0.0, Vector2.ONE * pop)
	var r := Rect2(Vector2(-330, -62), Vector2(660, 124))
	HD.panel(ko, r, Color(1.0, 0.45, 0.3), 18, 0.0, a)
	var hb := Vector2(-262, 0)
	HD.badge(ko, hb, 34, Color(1.0, 0.45, 0.3), a)
	HD.icon(ko, "hull", hb + Vector2(0, 1), 24, Color(1.0, 0.55, 0.4), a)
	var f := HD.head_font(); var bf := HD.body_font()
	HD.text(ko, f, Vector2(-206, 14), "KNOCKED OUT", 62, Color(1.0, 0.82, 0.62), 0, 9, a)
	HD.text(ko, bf, Vector2(-206, 46), "Dodger is patching Vesk up at the last checkpoint...", 20, Color(0.88, 0.95, 1.0), 0, 5, a * clampf((t - 0.4) / 0.3, 0.0, 1.0))
	ko.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
