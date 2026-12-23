extends CanvasLayer
## Loading screen shown between New Game and the opening cutscene (2026-12-08, Spencer: "no buffer or stoppage").
## cutscenes.gd puts it up, rehearses the opening behind it (cutscenes._preroll: every shot drawn once, voices,
## models and effects loaded) and takes it down when the scene is ready to play smoothly.
## Look: "porch lights" — a blurred view of the level, SKYHARBOR, a junk tip, and a string of bulbs that light
## up with progress. `progress` 0..1 is set by the caller; `done()` fades it out and frees it.

const FRAME := "shader_type canvas_item; void fragment(){ vec2 d = UV - 0.5; COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.25, 0.75, length(d * vec2(1.0, 1.2))) * 0.8); }"
var progress := 0.0
var place := "Vesk's Junkyard  ·  7:58 AM"
## o730: a screen that another takes over from leaves its tip and how far its bulbs were, so the change can't be seen
static var _left := { t = -100000, tip = "", to = 0.0 }
var _from := 0.0
var _tip := ""
var _shown := 0.0
var _root: Control
var _bulbs: Array = []
var _label: Label
var _a := 0.0
var _closing := false
const N_BULBS := 24
const TIPS := [
	"Hold jump in the air to glide on your jets. Dodger says it looks \"dignified\". It does not.",
	"Crates hide sprockets. Sprockets buy upgrades. Upgrades hit harder. It's a whole economy.",
	"Lost? Dodger can ping the way forward. He will also tell you it's obvious.",
	"Wrench a Scrap Roller and it blows up on the next bot it meets. Rollers hate that.",
	"Broken railings mean a long way down. Skyharbor is mostly down.",
]

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new(); _root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.color = Color(0.03, 0.025, 0.02)
	_root.add_child(bg)
	# the level behind it, blurred and dimmed (a still of the junkyard, so nothing has to render live)
	var tex: Texture2D = load("res://textures/loading_junkyard.jpg") if ResourceLoader.exists("res://textures/loading_junkyard.jpg") else null
	if tex:
		var pic := TextureRect.new(); pic.texture = tex; pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.modulate = Color(0.55, 0.55, 0.55)
		_root.add_child(pic)
	var vig := ColorRect.new(); vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(FRAME)      # (o727 has drawn it behind the title)
	var sm := ShaderMaterial.new(); sm.shader = sh; vig.material = sm
	_root.add_child(vig)
	var title_f: Font = load("res://fonts/LilitaOne-Regular.ttf")
	var body_f: Font = load("res://fonts/Nunito.ttf")
	var sten_f: Font = load("res://fonts/SairaStencilOne-Regular.ttf")
	var gold := Color(1.0, 0.82, 0.48)
	var cream := Color(0.95, 0.9, 0.82)
	var t := _text("SKYHARBOR", title_f, 84, gold)
	t.add_theme_color_override("font_shadow_color", Color(0.42, 0.23, 0.06)); t.add_theme_constant_override("shadow_offset_y", 5)
	t.add_theme_constant_override("shadow_offset_x", 0)
	_place(t, Vector2(0.055, 0.66))
	var s := _text(place, body_f, 24, cream); _place(s, Vector2(0.058, 0.79))
	var tip_h := _text("JUNK TIP", title_f, 22, gold); tip_h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(tip_h, Vector2(0.62, 0.075), Vector2(0.325, 0.05))
	_tip = TIPS[randi() % TIPS.size()]
	if Time.get_ticks_msec() - int(_left.t) < 10000: _tip = _left.tip; _from = _left.to; _shown = _from; _a = 1.0      # (the same picture is up already: no fade)
	_left.t = -100000
	var tip := _text(_tip, body_f, 20, cream)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(tip, Vector2(0.62, 0.12), Vector2(0.325, 0.2))
	_label = _text("LOADING", sten_f, 22, gold); _label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_label, Vector2(0.75, 0.81), Vector2(0.192, 0.05))
	var rope := ColorRect.new(); rope.color = Color(0.23, 0.16, 0.11); rope.anchor_left = 0.058; rope.anchor_right = 0.942
	rope.anchor_top = 0.905; rope.anchor_bottom = 0.905; rope.offset_bottom = 4; _root.add_child(rope)
	for i in N_BULBS:
		# two stacked bulbs per socket: a dim one, and a lit one (with glow) faded in by modulate as loading goes
		var x := lerpf(0.058, 0.942, float(i) / (N_BULBS - 1))
		for lit_one in [false, true]:
			var b := Panel.new()
			var st := StyleBoxFlat.new(); st.set_corner_radius_all(11)
			st.bg_color = Color(1.0, 0.75, 0.3) if lit_one else Color(0.29, 0.23, 0.18)
			if lit_one: st.shadow_color = Color(1.0, 0.7, 0.24, 0.55); st.shadow_size = 14
			b.add_theme_stylebox_override("panel", st)
			b.anchor_left = x; b.anchor_right = x; b.anchor_top = 0.907; b.anchor_bottom = 0.907
			b.offset_left = -11; b.offset_right = 11; b.offset_top = -11; b.offset_bottom = 11
			_root.add_child(b)
			if lit_one: b.modulate.a = 0.0; _bulbs.append(b)
	_root.modulate.a = _a

func _text(s: String, f: Font, size: int, c: Color) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c); return l

func _place(c: Control, at: Vector2, size := Vector2(0.6, 0.12)) -> void:
	c.anchor_left = at.x; c.anchor_top = at.y; c.anchor_right = at.x + size.x; c.anchor_bottom = at.y + size.y
	_root.add_child(c)

func _process(dt: float) -> void:
	_a = move_toward(_a, 0.0 if _closing else 1.0, dt * (2.5 if _closing else 6.0))
	_root.modulate.a = _a
	_shown = move_toward(_shown, lerpf(_from, 1.0, clampf(progress, 0.0, 1.0)), dt * 1.5)
	var lit := _shown * N_BULBS
	var tt := Time.get_ticks_msec() * 0.001
	for i in N_BULBS:
		var on := clampf(lit - i, 0.0, 1.0)
		(_bulbs[i] as Control).modulate.a = on * (0.9 + 0.1 * sin(tt * 9.0 + i * 1.7))
	_label.text = "LOADING" + ".".repeat(int(tt * 2.0) % 4)
	if _closing and _a <= 0.0: queue_free()

## another loading screen comes up over this one next
func hand_over() -> void:
	_left = { t = Time.get_ticks_msec(), tip = _tip, to = _shown }

## Fill the last bulbs, then fade out (the caller's scene starts from black underneath).
func done() -> void:
	progress = 1.0
	_closing = true

## For a draw this frame (true once fully covering the screen).
func covering() -> bool:
	return _a >= 0.99
