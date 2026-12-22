extends RefCounted
## puff507 (PC): traffic.gd's smoke trails. About 850 puffs are alive at once and the script moved, grew and faded each of
## them every frame and sent the whole list to the graphics card. A puff only ever drifts straight, so now it is written
## once, when it is born (place, drift, birth time, life, size in its transform; colour as before), and the shader works out
## the rest from the clock. Same formula as traffic._puffs. The clock is traffic's own, so it stops when the traffic does.
## `--no-puff507`: the old way. `--puff507-check=<dir>` (xvfb): old and new drawn side by side and compared.
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-puff507")
## The sky cars on their lanes (far ones already take turns): those outside the picture are placed every 4th frame.
static var CARS: bool = not OS.get_cmdline_user_args().has("--no-puff507")

const SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, fog_disabled;
uniform float now = 0.0;
varying vec4 col;
void vertex() {
	// MODEL_MATRIX[0] = life, size, birth; [1] = drift; [3] = where it was born
	float life = max(MODEL_MATRIX[0].x, 0.0001);
	float age = now - MODEL_MATRIX[0].z;
	float u = age / life;
	float sc = u < 1.0 ? MODEL_MATRIX[0].y * (0.6 + u * 1.8) : 0.0;
	vec4 at = vec4(MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * age, 1.0);
	col = COLOR;
	col.a *= (1.0 - min(u, 1.0)) * min(1.0, u * 8.0 + 0.2);
	// face the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], at);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(sc, 0, 0, 0), vec4(0, sc, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = smoothstep(1.0, 0.25, d);
	ALBEDO = col.rgb;
	ALPHA = a * col.a;
}
"""

static func row(pos: Vector3, vel: Vector3, size: float, life: float, birth: float) -> Transform3D:
	return Transform3D(Basis(Vector3(life, size, birth), vel, Vector3.ZERO), pos)
