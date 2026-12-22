extends Node
## room615 (`--no-room615` = off; PC only, nothing changed on phones or the web): rooms behind the windows that never had one
## (g648): env361's windows (the plaza's back faces, the Market Terrace's north wall and the other dressed walls), the Roof
## Gardens ticket booth and the goliath gantry's cab over the lift bridge. They were a flat picture of a lit window, a pale
## plate and a glowing plate. Each now shows a room worked out per pixel behind its glass (room615.gdshader, front502's rooms;
## the cab gets a crane cab: a console with lit buttons, the operator's seat, a back window on the sky).
## No geometry is added and no draw: the window's own surface gets the new material. The outside stays as it was: env361's
## frame and mullions are still its picture's pixels, the booth's and the cab's other faces keep their old colour and glow.
##   kit()    routes_look.gd kit(): the booth's glass and the cab's window, in the kit's own mesh (so every placed copy has it)
##   build()  late area file: env361's window batches
const Device := preload("res://scripts/device.gd")
const SHADER := preload("res://scripts/level/room615/room615.gdshader")
# kit -> pane material -> [kind, light, depth]
const KITS := {
	"rt_ticket_booth": { "k_glass_f4e0b0": [0.0, 1.2, 0.9] },
	"yd_goliath": { "k_glow_ffd9a0": [0.7, 1.9, 1.8] },
}
const LIT_LIGHT := 1.8
const DARK_LIGHT := 0.6
static var ON: bool = not OS.get_cmdline_user_args().has("--no-room615")
static var _follow: Array = []      # [old material, its glow when built, the new material]
static var _env := {}               # old env361 window material instance id -> new material
static var _kit_ids: PackedInt64Array = PackedInt64Array()     # the kit panes' new materials
static var stats := { kits = 0, batches = 0, windows = 0 }

var _t := 0.0
var _said := false

static func _on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

static func _note_glow(old: Material, m: ShaderMaterial) -> void:
	var b := old as BaseMaterial3D
	if b and b.emission_enabled and b.emission_energy_multiplier > 0.01: _follow.append([b, b.emission_energy_multiplier, m])

## names[i] = the model's own name for surface i of `am`
static func kit(path: String, am: ArrayMesh, names: Array) -> void:
	var k := path.get_file().get_basename()
	if not KITS.has(k) or not _on() or am == null: return
	var todo: Dictionary = KITS[k]
	var whole := am.get_aabb()
	for s in mini(names.size(), am.get_surface_count()):
		var nm := String(names[s])
		if not todo.has(nm): continue
		var v: PackedVector3Array = am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		if v.is_empty(): continue
		var bb := AABB(v[0], Vector3.ZERO)
		for q in v: bb = bb.expand(q)
		var c := bb.get_center()
		var n := Vector3(0, 0, signf(c.z - whole.get_center().z)) if bb.size.z < bb.size.x else Vector3(signf(c.x - whole.get_center().x), 0, 0)
		if n.length() < 0.5: n = Vector3(0, 0, 1)
		var o: Array = todo[nm]
		var old := am.surface_get_material(s)
		var m := ShaderMaterial.new(); m.shader = SHADER
		m.set_shader_parameter("mode", 1)
		m.set_shader_parameter("pane_c", c); m.set_shader_parameter("pane_h", bb.size * 0.5); m.set_shader_parameter("pane_n", n)
		m.set_shader_parameter("kind", o[0]); m.set_shader_parameter("light", o[1]); m.set_shader_parameter("depth", o[2])
		var b := old as BaseMaterial3D
		if b:
			m.set_shader_parameter("glass_albedo", b.albedo_color)
			var e := Color(0, 0, 0)
			if b.emission_enabled: e = b.emission.srgb_to_linear() * b.emission_energy_multiplier
			m.set_shader_parameter("glass_emit", Vector3(e.r, e.g, e.b))
		_note_glow(old, m)
		am.surface_set_material(s, m)
		_kit_ids.append(m.get_instance_id())
		stats.kits += 1
		if OS.get_cmdline_user_args().has("--room615-log"): print("[room615] %s %s: pane %s..%s facing %s" % [k, nm, bb.position.snapped(Vector3.ONE * 0.01), bb.end.snapped(Vector3.ONE * 0.01), n])

static func build(L: Node) -> void:
	if not _on(): return
	var n := new(); n.name = "Room615"
	L.add_child(n)
	for mi in L.find_children("E361_win_*", "MultiMeshInstance3D", true, false): _swap(mi)

func _ready() -> void:
	get_tree().node_added.connect(_added)

## env361 builds its areas over a few frames after the level: each window batch as it comes in
func _added(nd: Node) -> void:
	if nd is MultiMeshInstance3D and String(nd.name).begins_with("E361_win_"): _swap(nd)

static func _swap(mi: MultiMeshInstance3D) -> void:
	var old := mi.material_override as StandardMaterial3D
	if old == null or old.albedo_texture == null: return
	var id := old.get_instance_id()
	if not _env.has(id):
		var lit := old.emission_enabled
		var m := ShaderMaterial.new(); m.shader = SHADER
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("src_tex", old.albedo_texture)
		m.set_shader_parameter("src_emit", old.emission_energy_multiplier if lit else 0.0)
		m.set_shader_parameter("kind", 0.5); m.set_shader_parameter("depth", 1.3)
		m.set_shader_parameter("light", LIT_LIGHT if lit else DARK_LIGHT)
		_note_glow(old, m)
		_env[id] = m
	mi.material_override = _env[id]
	stats.batches += 1
	stats.windows += mi.multimesh.instance_count if mi.multimesh else 0
	if OS.get_cmdline_user_args().has("--room615-log"): print("[room615] %s: %d windows" % [mi.get_path(), mi.multimesh.instance_count if mi.multimesh else 0])

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if not _said and Engine.get_process_frames() > 300:
		_said = true
		print("[room615] %d kit panes, %d env361 window batches (%d windows)" % [stats.kits, stats.batches, stats.windows])
		if get_tree().node_added.is_connected(_added): get_tree().node_added.disconnect(_added)
		if OS.get_cmdline_user_args().has("--room615-log"): _where()
	for e: Array in _follow:
		(e[2] as ShaderMaterial).set_shader_parameter("gain", (e[0] as BaseMaterial3D).emission_energy_multiplier / float(e[1]))

## (`--room615-log`) where the changed windows are: each batch's first windows and every placed copy of the two kits
func _where() -> void:
	var mine := {}
	for e: Array in _follow: mine[(e[2] as Object).get_instance_id()] = true
	for v in _env.values(): mine[(v as Object).get_instance_id()] = true
	for id in _kit_ids: mine[id] = true
	for g in get_parent().find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var xfs: Array = []
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			var kept = g.get_meta("xforms") if g.has_meta("xforms") else null      # (env361 keeps them: headless runs read back nothing)
			for i in mini(mm.instance_count, 6): xfs.append((g as Node3D).global_transform * (kept[i] if kept is Array and i < (kept as Array).size() else mm.get_instance_transform(i)))
		elif g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh; xfs.append((g as Node3D).global_transform)
		var hit := (g as GeometryInstance3D).material_override != null and mine.has((g as GeometryInstance3D).material_override.get_instance_id())
		if mesh and not hit:
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s)
				if m and mine.has(m.get_instance_id()): hit = true; break
		if not hit: continue
		for xf: Transform3D in xfs:
			print("[room615-at] %s at %s facing %s" % [g.name, xf.origin.snapped(Vector3.ONE * 0.1), (xf.basis.z.normalized()).snapped(Vector3.ONE * 0.01)])
