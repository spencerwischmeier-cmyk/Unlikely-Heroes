extends RefCounted
## vfx498: blast marks, shock rings and hit glows sit cleanly on the world. PC, Forward+ only; `--no-vfx498` = off.
## vfx255 gave the particles soft edges, but these fight effects are plain cards (systems/fx59.gd) and never got any:
##   GROUND  the scorch mark (up to 2.7 m) and the shock rings were flat quads at the height of one ray in the middle: at a
##           ledge they hung in the air, at a kerb or a raised tile they were cut in a straight line. They are now painted
##           on the floor under them (vfx498_ground.gdshaderinc); same size, colour, timing and count.
##   GLOW    the pop where a shot lands and the thump bomb's glow are cards that face the lens, centred on or near a
##           surface, so half was sliced off. They get a soft edge, and the pop moves a hand's width toward the lens
##           (a card centred in a surface would be faded away whole, see fx497).
##   STEAM   env361's wall steam (59 emitters) is additive but not marked see-through, so vfx255 took it for solid and
##           passed it over: no soft edge, no fade at the lens, a hard cut at 70 m. Now it gets all three.
## Warning rings (FX.warn_ring) are left alone: they tell the player where a hit lands.
## `--vfx498-log` prints each blast mark's fit to the floor (vfx498_probe.gd).
const SOFT := 0.2       # metres over which a glow fades into a surface
const PULL := 0.2       # metres the pop moves toward the lens

static var ON: bool = not OS.get_cmdline_user_args().has("--no-vfx498") and load("res://scripts/level/vfx255/vfx255.gd").wanted()
static var LOG: bool = OS.get_cmdline_user_args().has("--vfx498-log")
static var _made := {}      # source material's id -> [source, ours] (fx59 keeps its materials for good, as many as it has looks)
static var _box: BoxMesh

## A floor mark's look and shape on this mesh. `m` is the look it would have had (kept as is when off). `card`: the flat
## mesh to use instead, for a blast in the air with no floor within reach (its ring still shows, as before).
static func ground(mi: MeshInstance3D, m: StandardMaterial3D, add: bool, card: Mesh = null) -> void:
	if not ON or card != null:
		if card != null: mi.mesh = card
		mi.material_override = m; return
	if _box == null: _box = BoxMesh.new()
	mi.mesh = _box
	var id := m.get_instance_id()
	if not _made.has(id):
		var s := ShaderMaterial.new()
		s.shader = preload("res://scripts/level/vfx498/vfx498_add.gdshader") if add else preload("res://scripts/level/vfx498/vfx498_mix.gdshader")
		s.set_shader_parameter("albedo", m.albedo_color)
		s.set_shader_parameter("tex", m.albedo_texture)
		if m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
			s.set_shader_parameter("near_a", m.distance_fade_min_distance); s.set_shader_parameter("near_b", m.distance_fade_max_distance)
		_made[id] = [m, s]
	mi.material_override = _made[id][1]

## A floor mark's fade, 0 = full to 1 = gone (the node's `transparency` does nothing to the painted ones).
static func fade(mi: MeshInstance3D, t: float) -> void:
	if ON and mi.mesh == _box: mi.set_instance_shader_parameter("gone", t)
	else: mi.transparency = t

## A lens-facing glow's look with a soft edge.
static func glow(m: StandardMaterial3D) -> StandardMaterial3D:
	if not ON: return m
	var id := m.get_instance_id()
	if not _made.has(id):
		var k := m.duplicate() as StandardMaterial3D
		k.proximity_fade_enabled = true; k.proximity_fade_distance = SOFT
		_made[id] = [m, k]
	return _made[id][1]

## Where a glow on a surface is drawn: a little toward the lens, never closer than half way.
static func lift(n: Node3D, pos: Vector3) -> Vector3:
	if not ON: return pos
	var cam := n.get_viewport().get_camera_3d()
	if cam == null: return pos
	var d := cam.global_position - pos
	return pos + d.normalized() * minf(PULL, d.length() * 0.5)

## A look that adds light but isn't marked see-through (the engine draws it see-through all the same).
static func additive_only(m: BaseMaterial3D) -> bool:
	return ON and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
