extends Node
## shade341 (`--no-shade341` = off): characters are lit like the place they stand in.
## Measured with shade341_probe.gd (a shade spot and a sunny twin on the same floor, each character beside a block that
## wears the floor's own material; report and stills in manager/shade341):
##  - Vesk, the rollers and the citizens darken in shade like the scenery does (phone renderer: median ratio ~1).
##  - Dodger did not: under piers, decks and roofs his shell stayed 1.4-2x as bright as the scenery around him.
##    His body is fully metallic (dodger_body.glb: metallic 1), so nearly all his light is reflection, and the sky
##    reflection is never occluded: under a deck he still mirrored open sky. (Moving his eye light off his shell
##    was tried first and changed nothing.)
##  - Fix: the level's own collision geometry says where he is (every 0.25 s, eased): a ray to the sun (is he in its
##    shadow?) and five rays up / 50 deg off up (how much roof is over him). His body gets its own copy of its
##    material with an ambient-occlusion value (ao_light_affect 0: the sun and lamps are untouched, only sky light
##    and sky reflection are dimmed): 1 in the sun (his sunlit look is unchanged), 0.4 in shadow under open sky,
##    down to 0.3 under a full roof. Eye, lens glow and colours untouched. Only the in-game Dodger; the cutscene
##    drones keep the shared material.
##  - On Forward+ (PC) it stands down while the level's SDFGI is on (SDFGI lights and occludes reflections there; not
##    measured in the cloud, see the report) and works as on phone when GI is off in the settings.
##    `--shade341-pc` forces it on with SDFGI too, for testing.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-shade341")
static var inst: Node = null
static var bypass := false          # (probe: draw the old look for a before frame)
const SHADE_AO := 0.4       # in the sun's shadow, open sky above
const ROOF_AO := 0.3        # in the sun's shadow under a full roof
var sun: DirectionalLight3D
var drone: Node3D
var mats: Array = []                 # override copies on the body
var img: Image
var tex: ImageTexture
var ao := 1.0
var _t := 0.0

static func wanted() -> bool:
	return ON

## PC with SDFGI on: stand down (checked each refresh, so a settings change mid-play is followed)
func _gi_on() -> bool:
	if RenderingServer.get_current_rendering_method() != "forward_plus": return false
	if OS.get_cmdline_user_args().has("--shade341-pc"): return false
	var env: Environment = drone.get_world_3d().environment if drone.get_world_3d() else null
	if env == null:
		var cam := drone.get_viewport().get_camera_3d()
		if cam and cam.environment: env = cam.environment
	return env != null and env.sdfgi_enabled

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	img = Image.create(1, 1, false, Image.FORMAT_L8); img.fill(Color.WHITE)
	tex = ImageTexture.create_from_image(img)

func _exit_tree() -> void:
	if inst == self: inst = null

static func _is_dodger(c: Node) -> bool:
	return c.get_script() and String(c.get_script().resource_path).ends_with("systems/dodger.gd") and c.get("drone")

func _find() -> void:
	drone = preload("res://scripts/level/load454/load454.gd").dodger(get_tree(), _is_dodger)   # load454: Main's own children first
	if drone == null:
		for c in get_tree().root.find_children("*", "Node", true, false):
			if _is_dodger(c): drone = c.drone; break
	if drone == null: return
	for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if (l as DirectionalLight3D).visible and (l as DirectionalLight3D).shadow_enabled: sun = l; break
	var body := drone.find_child("DodgerBody", true, false)
	if body == null: drone = null; return
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s) as BaseMaterial3D
			if src == null: continue
			var cp := src.duplicate() as BaseMaterial3D
			cp.ao_enabled = true; cp.ao_texture = tex; cp.ao_light_affect = 0.0
			cp.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.set_surface_override_material(s, cp)
			mats.append(cp)

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if drone == null or not is_instance_valid(drone):
		drone = null; mats.clear(); _find()
		if drone == null: _t = 2.0    # (whole-tree search: not every refresh while there is no Dodger)
		return
	update(false)

## sky the body can see: 5 rays (up, and 50 deg off up to four sides), 14 m
func cover(p: Vector3) -> float:
	var sp := drone.get_world_3d().direct_space_state
	var hits := 0
	for d in [Vector3.UP, Vector3(0.77, 0.64, 0), Vector3(-0.77, 0.64, 0), Vector3(0, 0.64, 0.77), Vector3(0, 0.64, -0.77)]:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.35, 0), p + Vector3(0, 0.35, 0) + d * 14.0, 1)
		if not sp.intersect_ray(q).is_empty(): hits += 1
	return hits / 5.0

## is the sun blocked? (the sun's own shadow already darkens everything else here; in the sun, his look is unchanged)
func in_shadow(p: Vector3) -> bool:
	if sun == null: return false
	var a := p + Vector3(0, 0.2, 0)
	var q := PhysicsRayQueryParameters3D.create(a, a + sun.global_basis.z.normalized() * 90.0, 1)   # scenery layer only (not guard rails)
	return not drone.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func update(snap: bool) -> void:
	if drone == null: _find()
	if drone == null: return
	var p := drone.global_position
	var want := 1.0
	if not bypass and not _gi_on() and in_shadow(p): want = lerpf(SHADE_AO, ROOF_AO, cover(p))
	ao = want if snap else lerpf(ao, want, 0.35)
	img.fill(Color(ao, ao, ao)); tex.update(img)
