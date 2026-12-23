shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, fog_disabled;
// g649: Dodger's jet flame. The mesh is a hollow plume from the nozzle's mouth (y 0) to its point (y -len); looking through its edge
// fades it, tongues run down it, and `power` is the brightness drone_actor.gd gives it (his mood, flicker and bursts).
uniform vec4 color : source_color = vec4(0.1, 0.45, 1.0, 1.0);
uniform float power = 0.7;
uniform float len = 0.19;
uniform float core = 0.0;
uniform float ph = 0.0;
uniform float still = 0.0;   // a768: 1 = reduced flashing, the bright bands creep instead of racing
varying vec3 p;
void vertex() {
	p = VERTEX;
	float t = clamp(-VERTEX.y / len, 0.0, 1.0);
	VERTEX.xz += vec2(sin(TIME * 17.0 + ph - t * 5.0), cos(TIME * 13.0 + ph * 2.0 - t * 4.0)) * 0.006 * t * t;
}
void fragment() {
	float t = clamp(-p.y / len, 0.0, 1.0);
	float a = atan(p.x, p.z);
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = smoothstep(0.0, 0.85, face);
	float tongue = 0.5 + 0.5 * sin(a * 3.0 + sin(TIME * 7.0 + ph) * 1.5) * sin(a * 2.0 - TIME * 5.0 + ph);
	float run = 0.5 + 0.5 * sin(t * 13.0 - TIME * mix(34.0, 5.0, still) + ph + a * 2.0);
	float reach = 1.0 - smoothstep(0.35 + 0.35 * tongue, 0.75 + 0.25 * tongue, t);
	float body = mix(1.0, 0.75 + 0.35 * run, smoothstep(0.1, 0.5, t));
	ALBEDO = color.rgb * soft * reach * body * power * mix(0.62, 0.85, core);
}
