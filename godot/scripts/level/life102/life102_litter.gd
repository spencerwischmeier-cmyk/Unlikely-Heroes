extends Node3D
## life102 litter: tickets, flyers and scraps of paper that the wind chases down the dead tram line. One MultiMesh of
## small quads and one shader material; all the motion is in the vertex shader (each piece loops its lane, tumbling and
## skipping along the floor), so there is no per-frame script work beyond a distance check twice a second. No lights,
## no instance uniforms, no colliders. `lanes` = [[Rect2 (xz box), wind direction]], `count` pieces split over the lanes.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 wind = vec3(0.0, 0.0, -1.0);
uniform float len = 12.0;
uniform float speed = 1.3;
varying float vh;
void vertex() {
	float id = float(INSTANCE_ID);
	float h = fract(sin(id * 12.9898) * 43758.5453);
	float h2 = fract(sin(id * 78.233) * 12345.678);
	vh = fract(sin(id * 4.1414) * 9371.17);
	float ph = fract(TIME * speed * (0.6 + h * 0.8) / len + h2);
	float tum = TIME * (2.0 + h * 3.0) + id;
	float c = cos(tum); float s = sin(tum);
	vec3 v = VERTEX;
	vec3 r = vec3(v.x * c, v.y * c * 0.5 + v.x * s * 0.6, v.y * s + 0.0);
	float skip = abs(sin(ph * len * 0.55 + id)) * (0.25 + 0.5 * h);
	vec3 side = vec3(wind.z, 0.0, -wind.x);
	vec3 off = wind * (ph * len - len * 0.5) + side * sin(ph * 9.0 + id) * 0.8 + vec3(0.0, 0.1 + skip, 0.0);
	// fade by shrinking at both ends of the lane so the loop never pops
	float k = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.94, 1.0, ph));
	VERTEX = r * k + off;
}
void fragment() {
	float h = vh;
	vec3 base = mix(vec3(0.93, 0.9, 0.8), vec3(0.95, 0.78, 0.45), step(0.7, h));
	ALBEDO = base * (0.82 + 0.18 * h);
}
"""
static var _shader: Shader
static var _mesh: QuadMesh

var insts: Array = []
var centres: Array = []   # lane centres for the distance check
var _chk := 0.0
var pieces := 0

func setup(lanes: Array, count: int) -> void:
	if _shader == null:
		_shader = Shader.new(); _shader.code = SHADER
		_mesh = QuadMesh.new(); _mesh.size = Vector2(0.26, 0.34)
	var rng := RandomNumberGenerator.new(); rng.seed = 102
	for i in lanes.size():
		var r: Rect2 = lanes[i][0]
		var wind: Vector3 = lanes[i][1]
		var n := maxi(1, int(round(float(count) * (0.6 if i == 0 else 0.4))))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _mesh
		mm.instance_count = n
		for j in n:
			# the instance origin sits at the lane's centre line; the shader slides it along the wind
			var x := rng.randf_range(r.position.x + 0.5, r.end.x - 0.5)
			mm.set_instance_transform(j, Transform3D(Basis.IDENTITY, Vector3(x, 0, r.get_center().y)))
		var mat := ShaderMaterial.new(); mat.shader = _shader
		mat.set_shader_parameter("wind", wind); mat.set_shader_parameter("len", r.size.y)
		var inst := MultiMeshInstance3D.new(); inst.multimesh = mm; inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.extra_cull_margin = 30.0
		add_child(inst); insts.append(inst)
		centres.append(Vector3(r.get_center().x, 0, r.get_center().y))
		pieces += n

func _process(dt: float) -> void:
	_chk -= dt
	if _chk > 0.0: return
	_chk = 0.5
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	for i in insts.size():
		insts[i].visible = (centres[i] as Vector3).distance_to(pl.global_position) < 70.0
