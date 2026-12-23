extends Control
## BOSS CARD (card47): the freeze-frame boss introduction. At the peak of the boss's signature move the
## frame freezes (the real frame, grabbed from the viewport and re-graded into a hazard-yellow / navy halftone
## print), the boss itself is paused, and a Grudd Industries nameplate drops in on chains over a scrolling
## OVERHEAD LOAD band, with a paper safety-inspection tag swinging off it (the joke) and a rubber stamp on the
## tag (the punchline). Then everything yanks away and the boss un-freezes mid-move.
## Driven by the cutscene clock (C.ct), so it pauses, seeks and skips with the scene; while fast-forwarding
## (skip, --cut-t) it is never shown. Used by scene_crane.gd; any boss can use it:
##   var card = BossCard.new(); card.setup(C, boss, {...}); C.root_ui.add_child(card)   (then wait card.LEN)
## `--no-card47` keeps the old slam-in title (C.show_boss) instead.

const LEN := 3.9          # seconds from freeze to the boss moving again
const T_BAND := 0.12
const T_PLATE := 0.30
const T_LAND := 0.62
const T_TAG := 0.85
const T_STAMP := 1.75
const T_OUT := 3.45

static func off() -> bool:
	return OS.get_cmdline_user_args().has("--no-card47")

var C: Node
var boss: Node
var t0 := 0.0
var info := {}            # title, plate (small header), tag_head, tag (Array of lines), stamp
var freeze: TextureRect
var mat: ShaderMaterial
var f_title: Font
var f_head: Font
var f_body: Font
var f_stamp: Font
var icon: Texture2D
var fired := {}
var boss_mode := Node.PROCESS_MODE_INHERIT

const FREEZE_SHADER := """
shader_type canvas_item;
uniform float amt = 0.0;     // 0 = the plain frame, 1 = the full print grade
uniform float zoom = 1.0;
uniform float flash = 0.0;
uniform vec2 px = vec2(1920.0, 1080.0);
vec3 duo(float l) {
	vec3 a = vec3(0.03, 0.04, 0.10);     // ink navy
	vec3 b = vec3(0.16, 0.20, 0.34);     // slate
	vec3 c = vec3(0.72, 0.30, 0.12);     // rust
	vec3 d = vec3(1.0, 0.80, 0.24);      // hazard yellow
	vec3 e = vec3(1.0, 0.96, 0.84);      // paper
	if (l < 0.3) return mix(a, b, smoothstep(0.0, 0.3, l));
	if (l < 0.55) return mix(b, c, smoothstep(0.3, 0.55, l));
	if (l < 0.8) return mix(c, d, smoothstep(0.55, 0.8, l));
	return mix(d, e, smoothstep(0.8, 1.0, l));
}
void fragment() {
	vec2 uv = (UV - 0.5) / zoom + 0.5;
	vec3 col = texture(TEXTURE, uv).rgb;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	l = clamp((l - 0.5) * 1.6 + 0.5, 0.0, 1.0);
	// halftone: a 45-degree dot screen that eats into the darker half
	vec2 p = UV * px;
	vec2 r = vec2(p.x + p.y, p.x - p.y) * 0.7071 / (7.0 * px.y / 1080.0);
	float dd = length(fract(r) - 0.5);
	float rad = sqrt(clamp(1.0 - l, 0.0, 1.0)) * 0.62;
	float dot_ = 1.0 - smoothstep(rad - 0.06, rad + 0.06, dd);
	float lh = l < 0.6 ? mix(l, l * 0.55, dot_) : l;
	vec3 g = duo(lh);
	// thin print registration lines across the frame
	g *= 1.0 - 0.06 * step(0.5, fract(p.y / (3.0 * px.y / 1080.0)));
	vec2 v = (UV - 0.5) * vec2(1.2, 1.0);
	g *= 1.0 - smoothstep(0.35, 0.85, length(v)) * 0.55;
	vec3 o = mix(col, g, amt * 0.9);
	o = mix(o, vec3(1.0, 0.97, 0.9), flash);
	COLOR = vec4(o, 1.0);
}
"""

func setup(c: Node, b: Node, d: Dictionary) -> void:
	C = c; boss = b; info = d; t0 = C.ct
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	f_title = load("res://fonts/SairaStencilOne-Regular.ttf")
	f_head = load("res://fonts/Oswald-Variable.ttf")
	f_body = load("res://fonts/Nunito.ttf")
	f_stamp = load("res://fonts/BlackOpsOne-Regular.ttf")
	if ResourceLoader.exists("res://textures/signs/grudd_icon.png"): icon = load("res://textures/signs/grudd_icon.png")
	# the freeze frame: the last rendered frame, graded in a shader
	var img: Image = preload("res://scripts/level/f755/f755.gd").frame(C.get_viewport())
	if img == null or img.is_empty(): img = Image.create(4, 4, false, Image.FORMAT_RGB8)   # headless/dummy renderer has no frame
	freeze = TextureRect.new()
	freeze.texture = ImageTexture.create_from_image(img)
	freeze.set_anchors_preset(Control.PRESET_FULL_RECT)
	freeze.stretch_mode = TextureRect.STRETCH_SCALE
	freeze.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	freeze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new(); mat.shader = preload("res://scripts/level/o618/once618.gd").of(FREEZE_SHADER)      # (o727 has drawn it behind the title)
	mat.set_shader_parameter("px", Vector2(img.get_width(), img.get_height()))
	freeze.material = mat
	add_child(freeze)
	var ink := Control.new(); ink.set_anchors_preset(Control.PRESET_FULL_RECT); ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(_draw_card.bind(ink))
	add_child(ink)
	# the boss holds its pose under the card
	if is_instance_valid(boss):
		boss_mode = boss.process_mode
		boss.process_mode = Node.PROCESS_MODE_DISABLED
	Snd.play("cutscenes_card_freeze", -1, 0.0)
	Snd.sting("sting_boss_card", -1.0, 18.0, LEN - 0.3)

func _exit_tree() -> void:
	_unfreeze_boss()

func _unfreeze_boss() -> void:
	if is_instance_valid(boss) and boss.process_mode == Node.PROCESS_MODE_DISABLED: boss.process_mode = boss_mode

func _once(k: String, at: float, u: float) -> bool:
	if u < at or fired.has(k): return false
	fired[k] = true; return true

func _process(_dt: float) -> void:
	if C == null or C.playing == "" or C.ffwd():
		queue_free(); return
	var u: float = C.ct - t0
	if _once("plate", T_LAND - 0.18, u): Snd.play("cutscenes_card_plate", -2, 0.0)
	if _once("stamp", T_STAMP, u): Snd.play("cutscenes_card_stamp", 2, 0.0)
	if _once("out", T_OUT, u):
		Snd.play("cutscenes_card_release", -1, 0.0)
	if _once("go", LEN - 0.12, u): _unfreeze_boss()
	# freeze grade: a quick flash, the grade snaps in, a slow push on the frozen frame
	var g := clampf(u / 0.16, 0, 1)
	var outk := clampf((u - T_OUT) / (LEN - T_OUT), 0, 1)
	mat.set_shader_parameter("amt", g * (1.0 - outk))
	mat.set_shader_parameter("flash", maxf(0.0, 1.0 - u / 0.14) * 0.85 + _bump(u, LEN - 0.16, 0.16) * 0.7)
	mat.set_shader_parameter("zoom", 1.0 + _ease_out(clampf(u / 0.3, 0, 1)) * 0.05 + u * 0.008 - outk * 0.06)
	freeze.visible = u < LEN
	for ch in get_children(): if ch != freeze: ch.queue_redraw()
	if u >= LEN + 0.05: queue_free()

func _bump(u: float, at: float, w: float) -> float:
	var k := (u - at) / w
	return 0.0 if k < 0.0 or k > 2.0 else (k if k < 1.0 else 2.0 - k)

func _ease_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)

func _back(k: float) -> float:   # overshoot ease
	k = clampf(k, 0, 1); var s := 1.9
	return 1.0 + (s + 1.0) * pow(k - 1.0, 3.0) + s * pow(k - 1.0, 2.0)

# ---------------------------------------------------------------- drawing
func _draw_card(cv: Control) -> void:
	var u: float = C.ct - t0
	var vs := cv.size
	var s := vs.y / 1080.0
	var away := _ease_in(clampf((u - T_OUT) / 0.4, 0, 1))
	_band(cv, u, vs, s, away)
	# the nameplate: falls on two chains, bounces, swings a little about its top edge
	var pw := 1020.0 * s; var ph := 262.0 * s
	var px := vs.x * 0.06
	var rest_y := vs.y * 0.16
	var fall := clampf((u - T_PLATE) / (T_LAND - T_PLATE), 0, 1)
	var y := lerpf(-ph - 40.0 * s, rest_y, fall * fall)
	var after := maxf(0.0, u - T_LAND)
	if u >= T_LAND: y = rest_y + sin(after * 22.0) * exp(-after * 7.0) * 22.0 * s
	y -= away * (rest_y + ph + 200.0 * s)
	var sw := sin(after * 5.5) * exp(-after * 2.2) * 0.035 if u >= T_LAND else 0.0
	var pivot := Vector2(px + pw * 0.5, y)
	_chains(cv, pivot, pw, s, sw)
	_cur_xf = Transform2D(sw, pivot)
	cv.draw_set_transform_matrix(_cur_xf)
	_plate(cv, Vector2(-pw * 0.5, 0), Vector2(pw, ph), s)
	# the inspection tag hangs off the plate's lower right corner on a string
	if u >= T_TAG:
		var k := u - T_TAG
		var hang := Vector2(-pw * 0.5 + 240.0 * s, ph - 8.0 * s)   # (left end: keeps the boss clear, Spencer 2026-12-07)
		var a := -0.55 * exp(-k * 2.4) * cos(k * 7.5) + 0.06
		a -= _ease_in(clampf((u - T_OUT) / 0.3, 0, 1)) * 0.6
		_tag(cv, hang, a, s, u)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _ease_in(k: float) -> float:
	return k * k * k

## A black OVERHEAD LOAD band across the frame, hazard stripes on its edges, text crawling along it.
func _band(cv: Control, u: float, vs: Vector2, s: float, away: float) -> void:
	if u < T_BAND: return
	var k := _back(clampf((u - T_BAND) / 0.28, 0, 1))
	var h := 84.0 * s
	var cy := vs.y * 0.76
	var rot := -0.045
	var x0 := lerpf(-vs.x * 1.2, -vs.x * 0.1, k) + away * vs.x * 1.4
	cv.draw_set_transform(Vector2(vs.x * 0.5, cy), rot, Vector2.ONE)
	var w := vs.x * 1.4
	var o := Vector2(x0 - vs.x * 0.5, -h * 0.5)
	cv.draw_rect(Rect2(o + Vector2(0, 10.0 * s), Vector2(w, h)), Color(0, 0, 0, 0.35))
	cv.draw_rect(Rect2(o, Vector2(w, h)), Color(0.07, 0.065, 0.06))
	var st := 14.0 * s
	for edge in [0.0, h - st]:
		cv.draw_rect(Rect2(o + Vector2(0, edge), Vector2(w, st)), Color(1, 0.78, 0.12))
		var step := 34.0 * s
		var n := int(w / step) + 2
		for i in n:
			var x := o.x + i * step - fmod(u * 60.0 * s, step)
			cv.draw_colored_polygon(PackedVector2Array([Vector2(x, o.y + edge), Vector2(x + step * 0.5, o.y + edge),
				Vector2(x + step * 0.5 - st, o.y + edge + st), Vector2(x - st, o.y + edge + st)]), Color(0.08, 0.07, 0.06))
	var txt := "OVERHEAD LOAD   •   STAND WELL CLEAR   •   GRUDD INDUSTRIES ACCEPTS NO RESPONSIBILITY   •   "
	var fs := int(34 * s)
	var tw_ := f_head.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var crawl := fmod(u * 90.0 * s, tw_)
	for i in 3:
		cv.draw_string(f_head, o + Vector2(-crawl + i * tw_, h * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.82, 0.3, 0.9))
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _chains(cv: Control, pivot: Vector2, pw: float, s: float, sw: float) -> void:
	for side in [-1.0, 1.0]:
		var at := pivot + Vector2(side * pw * 0.36, 0).rotated(sw)
		var top := Vector2(at.x + side * 30.0 * s, -20.0)
		var d := at - top
		var n := int(d.length() / (22.0 * s)) + 1
		for i in n:
			var p := top + d * (float(i) + 0.5) / n
			var ang := d.angle() + (PI * 0.5 if i % 2 == 0 else 0.0)
			var e := Vector2(cos(ang), sin(ang))
			var w := (13.0 if i % 2 == 0 else 7.0) * s
			cv.draw_line(p - e * w, p + e * w, Color(0.1, 0.1, 0.11), 7.0 * s)
			cv.draw_line(p - e * w, p + e * w, Color(0.55, 0.55, 0.58), 3.5 * s)

func _plate(cv: Control, o: Vector2, sz: Vector2, s: float) -> void:
	var r := Rect2(o, sz)
	cv.draw_rect(Rect2(o + Vector2(10, 14) * s, sz), Color(0, 0, 0, 0.45))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.18, 0.2); sb.set_corner_radius_all(int(10 * s))
	sb.border_color = Color(0.06, 0.06, 0.07); sb.set_border_width_all(int(5 * s))
	cv.draw_style_box(sb, r)
	# brushed steel: a lit top half and fine streaks
	cv.draw_rect(Rect2(o + Vector2(6, 6) * s, Vector2(sz.x - 12 * s, sz.y * 0.42)), Color(1, 1, 1, 0.05))
	for i in 18:
		var yy := o.y + 10 * s + i * (sz.y - 20 * s) / 18.0
		cv.draw_line(Vector2(o.x + 8 * s, yy), Vector2(o.x + sz.x - 8 * s, yy), Color(1, 1, 1, 0.025 if i % 3 else 0.045), 1.0)
	# hazard strip along the bottom edge
	var hs := Rect2(o + Vector2(14 * s, sz.y - 34 * s), Vector2(sz.x - 28 * s, 18 * s))
	cv.draw_rect(hs, Color(1, 0.78, 0.12))
	var step := 26.0 * s
	for i in range(1, int(hs.size.x / step)):   # (whole stripes only: a clipped one can fold and fail to triangulate)
		var x := hs.position.x + i * step
		if x + step * 0.5 > hs.end.x: break
		cv.draw_colored_polygon(PackedVector2Array([Vector2(x, hs.position.y), Vector2(x + step * 0.5, hs.position.y),
			Vector2(x + step * 0.5 - hs.size.y, hs.end.y), Vector2(x - hs.size.y, hs.end.y)]), Color(0.08, 0.07, 0.06))
	# rivets
	for p in [Vector2(20, 20), Vector2(sz.x - 20 * s, 20 * s) / s, Vector2(20, sz.y / s - 52), Vector2(sz.x / s - 20, sz.y / s - 52)]:
		var c: Vector2 = o + p * s
		cv.draw_circle(c, 7 * s, Color(0.07, 0.07, 0.08)); cv.draw_circle(c, 5 * s, Color(0.55, 0.56, 0.6))
		cv.draw_circle(c - Vector2(1.5, 1.5) * s, 2 * s, Color(0.9, 0.9, 0.92))
	# header: Grudd hard hat + plate text
	var hx := o.x + 40 * s
	if icon:
		cv.draw_texture_rect(icon, Rect2(Vector2(hx, o.y + 16 * s), Vector2(40, 40) * s), false)
		hx += 50 * s
	cv.draw_string(f_head, Vector2(hx, o.y + 50 * s), String(info.get("plate", "")), HORIZONTAL_ALIGNMENT_LEFT, sz.x - 120 * s, int(30 * s), Color(0.78, 0.79, 0.82))
	# the name, stencil-painted: a dark offset, then the yellow paint
	var title: String = info.get("title", "BOSS")
	var fs := int(156 * s)
	var tw_ := f_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	fs = int(fs * minf(1.0, (sz.x - 80 * s) / maxf(1.0, tw_)))
	var base := Vector2(o.x + 38 * s, o.y + sz.y - 52 * s)
	cv.draw_string(f_title, base + Vector2(5, 6) * s, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.03, 0.03, 0.04, 0.9))
	cv.draw_string(f_title, base, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.8, 0.16))

## The paper tag: swinging on its string from `hang` (plate space, the plate's left end), angle a.
func _tag(cv: Control, hang: Vector2, a: float, s: float, u: float) -> void:
	var tw_ := 520.0 * s; var th := 238.0 * s
	var string_l := 46.0 * s
	var pin := hang
	var top := pin + Vector2(0, string_l).rotated(a)
	cv.draw_line(pin, top, Color(0.85, 0.82, 0.7), 2.5 * s)
	var xf := Transform2D(a, top)
	var cur := _cur_xf   # the plate's transform: the tag nests inside it
	cv.draw_set_transform_matrix(cur * xf)
	var r := Rect2(Vector2(-tw_ * 0.5, 0), Vector2(tw_, th))
	cv.draw_rect(Rect2(r.position + Vector2(8, 10) * s, r.size), Color(0, 0, 0, 0.35))
	var notch := 22.0 * s
	var poly := PackedVector2Array([r.position + Vector2(notch, 0), Vector2(r.end.x - notch, r.position.y), Vector2(r.end.x, r.position.y + notch),
		r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, notch)])
	cv.draw_colored_polygon(poly, Color(0.95, 0.91, 0.79))
	cv.draw_polyline(poly + PackedVector2Array([poly[0]]), Color(0.6, 0.52, 0.38), 2.0 * s)
	cv.draw_circle(Vector2(0, 16 * s), 8 * s, Color(0.75, 0.68, 0.52)); cv.draw_circle(Vector2(0, 16 * s), 4.5 * s, Color(0.2, 0.18, 0.15))
	var ink := Color(0.22, 0.17, 0.14)
	cv.draw_string(f_head, Vector2(r.position.x, 58 * s), String(info.get("tag_head", "SAFETY INSPECTION")), HORIZONTAL_ALIGNMENT_CENTER, tw_, int(30 * s), Color(0.62, 0.16, 0.1))
	cv.draw_line(Vector2(r.position.x + 30 * s, 72 * s), Vector2(r.end.x - 30 * s, 72 * s), Color(0.62, 0.16, 0.1, 0.6), 2.0 * s)
	var lines: Array = info.get("tag", [])
	for i in lines.size():
		cv.draw_string(f_body, Vector2(r.position.x + 30 * s, (118 + i * 44) * s), String(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, tw_ - 60 * s, int(36 * s), ink)
	# the stamp
	if u >= T_STAMP:
		var k := clampf((u - T_STAMP) / 0.09, 0, 1)
		var sc := lerpf(1.9, 1.0, k)
		var st: String = info.get("stamp", "")
		var fs := int(46 * s)
		var ssz := f_stamp.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, fs) + Vector2(36, 10) * s
		var c := Vector2(r.size.x * 0.3, th * 0.84)
		cv.draw_set_transform_matrix(cur * xf * Transform2D(-0.21, Vector2(sc, sc), 0.0, c))
		var red := Color(0.82, 0.1, 0.08, 0.88 * k)
		cv.draw_rect(Rect2(-ssz * 0.5, ssz), red, false, 5.0 * s)
		cv.draw_string(f_stamp, Vector2(-ssz.x * 0.5 + 18 * s, ssz.y * 0.5 - 12 * s), st, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red)
	cv.draw_set_transform_matrix(cur)

## the transform the plate is drawn with (set by draw_set_transform in _draw_card); _tag nests inside it
var _cur_xf := Transform2D.IDENTITY
