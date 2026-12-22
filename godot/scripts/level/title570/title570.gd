extends RefCounted
## title570 (`--no-title570` = off, PC only): the title screen's overlay (systems/ui56.gd). Its light shafts fade out to both
## sides and downwards instead of being four flat slabs with hard edges; the dark edge of the screen is worked out per pixel
## with a grain of one brightness step instead of a 128 px picture stretched over the screen, so it does not band.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-title570")
const COLS := 12

static func on() -> bool:
	return ON and not Device.lite()

## a shaft `w` wide at `x` along the top, leaning `lean` to the left at the bottom. As much light in all as the flat slab had
static func shaft(ci: CanvasItem, x: float, w: float, h: float, lean: float, c: Color) -> void:
	x -= w * 0.3; w *= 1.6                          # the soft sides reach past the old edges
	for r in 2:
		var y0 := -10.0 if r == 0 else h * 0.5; var y1 := h * 0.5 if r == 0 else h
		var k0 := 1.25 if r == 0 else 1.0; var k1 := 1.0 if r == 0 else 0.45
		var l0 := lean * maxf(y0, 0.0) / h; var l1 := lean * y1 / h
		for i in COLS:
			var u0 := float(i) / COLS; var u1 := float(i + 1) / COLS
			var a0 := c.a * 1.3 * _side(u0); var a1 := c.a * 1.3 * _side(u1)
			ci.draw_polygon(PackedVector2Array([Vector2(x + w * u0 - l0, y0), Vector2(x + w * u1 - l0, y0), Vector2(x + w * u1 - l1, y1), Vector2(x + w * u0 - l1, y1)]),
				PackedColorArray([Color(c, a0 * k0), Color(c, a1 * k0), Color(c, a1 * k1), Color(c, a0 * k1)]))

static func _side(u: float) -> float:
	var s := sin(u * PI)
	return s * s

## the same shade as ui56's radial picture: clear in the middle, `edge` at `r` screen sizes out
static func shade(v: TextureRect, edge: Color, r: float) -> void:
	var sh := Shader.new(); sh.code = """shader_type canvas_item;
uniform vec4 edge : source_color;
uniform float reach;
void fragment() {
	float k = clamp(length(UV - 0.5) / reach, 0.0, 1.0);
	float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(edge.rgb, edge.a * k + g / 128.0 * step(0.01, k));
}"""
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("edge", edge); m.set_shader_parameter("reach", r); v.material = m
