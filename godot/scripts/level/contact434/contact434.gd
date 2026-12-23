extends Node
## contact434 (level 1, PC): shadows and contact cues under everything that moves. Measured with contact434_probe.gd
## (`--contact434-probe=<tsv>`, report in /mnt/project-files/manager/contact434/report.md): at 8 fight / traversal spots,
## for each moving thing, whether the floor under it is darkened by its own shadow or a cue, where its sun shadow falls,
## and what is drawn over Vesk's spot when he is hidden.
##   flyers   the sun sits 30 degrees up, so the shadow of anything that hovers lands 1.7 x its height away from the spot
##            under it (a Tin Hornet at 3-4.6 m: 5-8 m off), nothing marks where it is over the floor. Now the hornets and
##            Dodger get the jumpcue275 contact dot (same look: a soft dark unshaded disc, drawn in the shader) right below
##            them: in from 0.4 m up, full by 1.2 m, out past 9-16 m (Dodger 6-12 m: he is always near), sized to the
##            flyer, a little weaker than Vesk's own. One ray each, every other frame, only within 45 m of the lens and
##            while it is drawn; a dead or hidden flyer's dot goes at once. Max MAX dots.
## Ten dot nodes made once (own material copy each, like jumpcue275's one). No grade, glow or rim change; no cast flags changed; signs / Label3D untouched. Phones: nothing (Device.phone()).
## `--no-contact434` leaves it out (area file).

var L: Node3D
const Device := preload("res://scripts/device.gd")
const C445 := preload("res://scripts/level/contact445/contact445.gd")   # contact445: decks/lifts ride, birds
const MAX := 10
const NEAR := 45.0
const SH := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float a = 0.0;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.03, 0.03, 0.04);
	ALPHA = a * (1.0 - smoothstep(0.3, 1.0, r));
}
"""
var _mat: ShaderMaterial
var _mesh: QuadMesh
var _dots: Array = []          # MeshInstance3D pool
var _who: Array = []           # [node, kind] per dot this frame
var _alpha: Dictionary = {}    # node id -> current alpha
var _flip := 0
var _dbg := OS.get_cmdline_user_args().has("--contact434-debug")
var _rq := PhysicsRayQueryParameters3D.new()
var _dodger: Node3D = null
var _ex: Dictionary = {}       # node id -> its colliders (rays pass through them)

## every cue node this adds (the probe hides them for its "off" picture)
func cue_nodes() -> Array:
	return _dots.filter(func(c): return is_instance_valid(c))

func _ready() -> void:
	if Device.phone():
		set_process(false); return
	var s: Shader = preload("res://scripts/level/o618/once618.gd").of(SH)   # o618: one object a text
	_mat = ShaderMaterial.new(); _mat.shader = s; _mat.render_priority = -1
	_mesh = QuadMesh.new(); _mesh.size = Vector2.ONE; _mesh.orientation = PlaneMesh.FACE_Y
	for i in MAX:
		var d := MeshInstance3D.new(); d.name = "Contact434Dot%d" % i
		d.mesh = _mesh; d.material_override = _mat.duplicate()
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		d.top_level = true; d.visible = false; C445.dot_setup(d)
		add_child(d); _dots.append(d)
	_rq.collision_mask = 1

func _flyers(cam: Camera3D) -> Array:
	var out: Array = []
	if _dodger == null or not is_instance_valid(_dodger):
		_dodger = Game.main.get_node_or_null("DodgerDrone") if Game.main else null
	if _dodger and _dodger.is_visible_in_tree(): out.append([_dodger, "dodger"])
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") == true or not (b as Node3D).is_visible_in_tree(): continue
		var sc: Script = b.get_script()
		if sc == null or not String(sc.resource_path).ends_with("enemy_hornet.gd"): continue
		if (b as Node3D).global_position.distance_to(cam.global_position) > NEAR: continue
		out.append([b, "hornet"])
	out.append_array(C445.birds(cam))
	out.sort_custom(func(x, y): return (x[0] as Node3D).global_position.distance_squared_to(cam.global_position) < (y[0] as Node3D).global_position.distance_squared_to(cam.global_position))
	return out.slice(0, MAX)

const O736 := preload("res://scripts/level/o736/o736.gd")     # o736: sleeps while nobody can see it
var _fl: Array = []; var _fl_n := 0
## the same few flyers for 4 frames, unless one of them goes
func _flyers_kept(cam: Camera3D) -> Array:
	_fl_n -= 1
	if _fl_n <= 0 or not _fl.all(func(e): return is_instance_valid(e[0]) and (e[0] as Node3D).is_visible_in_tree() and e[0].get("dead") != true):
		_fl_n = 4; _fl = _flyers(cam)
	return _fl

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_flip = 1 - _flip
	var fl := _flyers_kept(cam) if O736.ON else _flyers(cam)
	var seen := {}
	var space := get_viewport().world_3d.direct_space_state if get_viewport().world_3d else null
	for i in MAX:
		var d: MeshInstance3D = _dots[i]
		if i >= fl.size() or space == null:
			d.visible = false; continue
		var n: Node3D = fl[i][0]
		var kind: String = fl[i][1]
		var id := n.get_instance_id()
		seen[id] = true
		var p := C445.at(n)
		var want := 0.0
		# a fresh ray every other frame (or when the dot was off); in between the last floor is kept
		if _flip == 0 or not d.visible or not d.get_meta(&"ok", false):
			_rq.from = p; _rq.to = p - Vector3(0, 20.0, 0)
			if not _ex.has(id): _ex[id] = _rids(n)
			_rq.exclude = _ex[id]
			var h := space.intersect_ray(_rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.55: d.set_meta(&"ok", false)
			else: d.set_meta(&"ok", true); d.set_meta(&"y", (h.position as Vector3).y); d.set_meta(&"n", h.normal); C445.keep(d, h)
		var ok: bool = d.get_meta(&"ok", false)
		var fy: float = d.get_meta(&"y", 0.0)
		var fp := C445.floor_now(d, Vector3(p.x, fy, p.z)); fy = fp.y
		var ht := 0.0
		if ok:
			ht = p.y - fy
			var far_a: float = {"dodger": 6.0, "bird": 3.0}.get(kind, 9.0)
			var far_b: float = {"dodger": 12.0, "bird": 5.5}.get(kind, 16.0)
			var lo: float = 0.25 if kind == "bird" else 0.4
			want = smoothstep(lo, lo * 3.0, ht) * (1.0 - smoothstep(far_a, far_b, ht)) * float({"dodger": 0.34, "bird": 0.24}.get(kind, 0.38))
		var a: float = _alpha.get(id, 0.0)
		a = move_toward(a, want, dt * (6.0 if want > a else 4.0))
		_alpha[id] = a
		d.visible = a > 0.01
		if d.visible:
			var nrm: Vector3 = d.get_meta(&"n", Vector3.UP)
			var sz: float = float({"dodger": 0.55, "bird": 0.32}.get(kind, 0.8)) * lerpf(1.0, 1.5, clampf(ht / 10.0, 0.0, 1.0))
			var x := nrm.cross(Vector3.FORWARD).normalized() if absf(nrm.z) < 0.99 else Vector3.RIGHT
			var bs := Basis(x, nrm, x.cross(nrm)).orthonormalized().scaled(Vector3(sz, 1, sz))
			d.global_transform = Transform3D(bs, Vector3(p.x, fy, p.z) + nrm * 0.03)
			(d.material_override as ShaderMaterial).set_shader_parameter("a", a)
	for k in _alpha.keys(): if not seen.has(k): _alpha.erase(k); _ex.erase(k)
	if _dbg and Engine.get_process_frames() % 60 == 0:
		var vs := []
		for i in mini(fl.size(), MAX): vs.append("%s a %.2f vis %s ok %s" % [fl[i][1], _alpha.get((fl[i][0] as Node).get_instance_id(), -1.0), _dots[i].visible, _dots[i].get_meta(&"ok", false)])
		print("[contact434dbg] ", vs)

func _rids(n: Node) -> Array[RID]:
	var out: Array[RID] = []
	if Game.player: out.append((Game.player as CollisionObject3D).get_rid())
	if n is CollisionObject3D: out.append((n as CollisionObject3D).get_rid())
	for c in n.find_children("*", "CollisionObject3D", true, false): out.append((c as CollisionObject3D).get_rid())
	return out
