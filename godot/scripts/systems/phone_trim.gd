extends Node
## Phone draw-call trims, second pass (phone tier only; PC and desktop browsers are untouched). Each piece of
## the level costs a draw per material in the colour pass and again in every sun-shadow split it falls in;
## on a phone the frame rate tracks that count. This pass:
##  - the sun's shadow is one cascade over the nearest 32 m instead of two over 55 m (every caster was drawn
##    twice), with the cheap soft filter (and at most a 4096 map; the web build exports 2048): at a phone's
##    render size it reads the same next to Vesk
##  - small things stop drawing a little sooner (under 1 m: 28 m, under 2.5 m: 42 m, under 6 m: 70 m,
##    under 15 m: 105 m, inside the phone fog); big pieces (buildings, islands, the skyline) keep theirs
##  - small hanging signs (Label3D, and their boards) stop drawing past 50 m, mid-sized ones past 85 m;
##    big landmark lettering stays; the sign styling is not touched
## The static batcher (zzz_batcher.gd) also unrolls the still multimeshes and merges the dressing under the
## area life nodes on phones; `--no-phone-trim2` turns all of it off, to compare.

const Device := preload("res://scripts/device.gd")

static func on() -> bool:
	return Device.phone() and not OS.get_cmdline_user_args().has("--no-phone-trim2")

## `--phone-shadow-d=<m>` tries another sun-shadow distance (0: no sun shadow), for measuring
var shadow_d := 32.0
var n_cut := 0
var n_labels := 0

func _ready() -> void:
	if not on() or Game.level == null: queue_free(); return
	for a in OS.get_cmdline_user_args(): if a.begins_with("--phone-shadow-d="): shadow_d = float(a.substr(17))
	_sun()
	# after mobile_quality's sweep (one frame in) and before the batcher groups pieces by draw distance
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_ranges(Game.level)
	if OS.get_cmdline_user_args().has("--batch-log"): print("[phone-trim] %d pieces drawn less far, %d signs capped" % [n_cut, n_labels])

func _sun() -> void:
	var m = Game.main
	var sun: DirectionalLight3D = m.get("sun") if m else null
	if sun == null: return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = shadow_d
	if shadow_d <= 0.0: sun.shadow_enabled = false
	sun.directional_shadow_fade_start = 0.85
	# the PC project asks for an 8192 map; the web build already exports with 2048
	if int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)) > 4096:
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)

func _ranges(root: Node) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi is GPUParticles3D or gi is CPUParticles3D or _in_sky(gi): continue
		if gi is Label3D: _label(gi as Label3D); continue
		if _keep(gi): continue
		var big := _size(gi)
		var cap := 0.0
		if big < 1.0: cap = 28.0
		elif big < 2.5: cap = 42.0
		elif big < 6.0: cap = 70.0
		elif big < 15.0: cap = 105.0
		else: continue
		if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > cap:
			gi.visibility_range_end = cap
			gi.visibility_range_end_margin = minf(gi.visibility_range_end_margin, 4.0)
			n_cut += 1

## scripts whose nodes hold plain dressing (looks, area life, chaos clusters)
const DRESSING_SCRIPTS := ["chaos.gd", "docks_look.gd", "mast_look.gd", "yard_look.gd", "anim.gd", "garden_life.gd", "terrace_life.gd"]

## pickups, markers, gameplay pieces and anything that glows keep their distance (they are what Vesk looks for)
func _keep(gi: GeometryInstance3D) -> bool:
	var m: Material = gi.material_override
	if m == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
		m = (gi as MeshInstance3D).get_active_material(0)
	if m is BaseMaterial3D and ((m as BaseMaterial3D).emission_enabled or (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): return true
	if gi.get_script() != null: return true
	var p := gi.get_parent()
	while p and p != Game.level:
		if p is Area3D: return true
		# gameplay things (crates, switch targets, gates, movers) are scripted: only still dressing is trimmed
		if p.get_script() != null and not DRESSING_SCRIPTS.has(String(p.get_script().resource_path).get_file()): return true
		p = p.get_parent()
	return false

## signs: the label and the board pieces under it get the same cap
func _label(l: Label3D) -> void:
	var big := _size(l)
	if big >= 6.0: return
	var cap := 50.0 if big < 2.5 else 85.0
	if l.visibility_range_end > 0.0 and l.visibility_range_end <= cap: return
	l.visibility_range_end = cap
	n_labels += 1
	for c in l.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		if g.visibility_range_end <= 0.0 or g.visibility_range_end > cap: g.visibility_range_end = cap

## the largest extent of a piece in the world (a multimesh: of one instance)
func _size(gi: GeometryInstance3D) -> float:
	var ab := gi.get_aabb()
	var sc := gi.global_transform.basis.get_scale()
	if gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: return 999.0
		ab = mm.mesh.get_aabb()
		if mm.instance_count > 0: sc *= mm.get_instance_transform(0).basis.get_scale()
	return maxf(ab.size.x * sc.x, maxf(ab.size.y * sc.y, ab.size.z * sc.z))

func _in_sky(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p.name == "SkyWorld": return true
		p = p.get_parent()
	return false
