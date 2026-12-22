extends RefCounted
## vfix496 props: the ground316 findings outside Below84 that really looked wrong from the player's camera (the other
## most visible ones are by design, see manager/vfix496/report.md). `--no-vfix496` or `--no-vfix496-props` turns it off.
##
##  pigeons   (areas/plaza.gd) the plaza pigeons had no legs and sat 13 cm up in the air: they stand on two legs now.
##  fruit     (terrace/tkit.gd) the back row on the fruit stalls hung 11 cm over the counter: it lies on it, like the front row.
##  lanterns  (terrace/terrace_layout.gd) the lantern maker's stock hung 5 cm over his bench: it stands on it.
##  tower     (areas/yard.gd) the guard tower's searchlight hung in the air between floor and roof: it has a stand.
static var _on := -1
static var _legs: ArrayMesh
static var _leg_mat: StandardMaterial3D

static func on() -> bool:
	if _on < 0:
		var a := OS.get_cmdline_user_args()
		_on = 0 if a.has("--no-vfix496") or a.has("--no-vfix496-props") else 1
	return _on == 1

## two legs and feet for a plaza pigeon. Its frame stands DROP over the paving (as do all the plaza's birds).
const DROP := 0.1
static func pigeon_legs(f: Node3D) -> void:
	if not on(): return
	if _legs == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var leg := BoxMesh.new(); leg.size = Vector3(0.016, 0.07 + DROP, 0.016)
		var foot := BoxMesh.new(); foot.size = Vector3(0.05, 0.012, 0.075)
		for s in [-1.0, 1.0]:
			st.append_from(leg, 0, Transform3D(Basis(), Vector3(0.036 * s, (0.07 - DROP) * 0.5, 0.0)))
			st.append_from(foot, 0, Transform3D(Basis(), Vector3(0.036 * s, 0.008 - DROP, 0.02)))
		_legs = st.commit()
		_leg_mat = StandardMaterial3D.new(); _leg_mat.albedo_color = Color("c8664e"); _leg_mat.roughness = 0.9
	var mi := MeshInstance3D.new(); mi.name = "Legs496"; mi.mesh = _legs; mi.material_override = _leg_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0      # under 3 px past it
	f.add_child(mi)
