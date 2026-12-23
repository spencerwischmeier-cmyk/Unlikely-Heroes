extends Node
## Fast things leave no trail under TAA on the PC: what g661 (birds, cargo drones, fans, turbines) and g706 (bots, Crane Bot) share.
## TAA takes a thing's pixels fresh, and those it just left, when it hears that they were off screen a frame ago. So once a
## frame is drawn, the RenderingServer is told a fast piece is far away and then that it is back: the next frame is drawn with
## the piece where it belongs, and the engine takes "far away" for its last place. The node itself is never touched, nothing is
## ever drawn away from its place, and no shader or material changes. The anti-aliasing setting is left as it is.
const Device := preload("res://scripts/device.gd")
const FAST := 0.2                # rad/s across the view; slower pieces keep TAA's smoothing
const HOLD := 6                  # frames a piece stays treated after it slowed down: a wing stops for a moment at each end of its beat
const AWAY := Vector3(0, 9000, 0)
const MANY := 20                 # meshes under one parent
const EVERY := 3                 # a slow piece is looked at every third frame
static var _args := OS.get_cmdline_user_args()

static func can() -> bool:
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

class Piece:
	var g: Node3D                # a mesh, or the parent of many that never move on their own (the crane's jib: 100 bars)
	var many: Array[RID] = []    # their instances and where they sit in it
	var at: Array[Transform3D] = []
	var kids := -1               # its children when they were listed (another number, and the list is out of date); -1: a mesh
	var mid: Vector3             # of its box, own space
	var r: float                 # half its box's diagonal
	var last: Transform3D
	var hold := 0
	var n := 0                   # the frame `last` is from
	var kind := ""
	var fast := FAST             # rad/s across the view from which it is treated; 0 = always

var tag := ""                    # "g661" or "g706"
var _n := 0                      # frames
var stats := {}                  # kind -> frames x pieces treated
var us := 0                      # time spent
var most := 0
var busy := 0                    # most pieces in one frame

func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_after)
	set_process(DisplayServer.get_name() == "headless"); process_priority = 4001      # (nothing is ever drawn there: tests)
	if _args.has("--%s-test" % tag): add_child(load("res://scripts/level/%s/%s_test.gd" % [tag, tag]).new())

func _process(_dt: float) -> void: _after()

func _exit_tree() -> void:
	RenderingServer.frame_post_draw.disconnect(_after)
	if _args.has("--%s-log" % tag): print("[%s] %s most at once %d, worst %d us, mean %d us a frame" % [tag, stats, busy, most, us / maxi(1, _n)])

func _after() -> void:
	var vp := get_viewport(); var cam := vp.get_camera_3d() if vp else null
	if cam == null: return
	if not vp.use_taa and not _args.has("--%s-force" % tag): return
	var t0 := Time.get_ticks_usec(); _n += 1
	var go := pick(gather(cam), cam.get_camera_transform().origin, get_process_delta_time())
	refresh(go, cam.get_world_3d().scenario)
	var u := Time.get_ticks_usec() - t0; us += u; most = maxi(most, u); busy = maxi(busy, go.size())

## the pieces to look at in this frame
func gather(_cam: Camera3D) -> Array: return []

func pieces(b: Node, kind: String, old := []) -> Array:
	var had := {}; for p: Piece in old: if is_instance_valid(p.g): had[p.g.get_instance_id()] = p
	var o := []; var under := {}
	for g: GeometryInstance3D in b.find_children("*", "GeometryInstance3D", true, false) + ([b] if b is GeometryInstance3D else []):
		var mesh := mesh_of(g)
		if mesh == null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var m: Material = g.material_override
		if m == null and mesh.get_surface_count() > 0: m = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else mesh.surface_get_material(0)
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue      # (writes no motion)
		under.get_or_add(g.get_parent(), []).append(g)
	for n: Node in under:
		if under[n].size() >= MANY and n is Node3D: o.append(_piece(kind, had, n, under[n]))
		else: for g: GeometryInstance3D in under[n]: o.append(_piece(kind, had, g, []))
	return o

func _piece(kind: String, had: Dictionary, n: Node3D, of: Array) -> Piece:
	var p: Piece = had.get(n.get_instance_id())
	if p == null: p = Piece.new(); p.g = n; p.last = n.get_global_transform_interpolated(); p.n = _n; p.kind = kind
	var box := AABB(); p.many.clear(); p.at.clear()
	if of.is_empty(): box = (n as GeometryInstance3D).get_aabb()
	for g: GeometryInstance3D in of:
		if not g.visible: continue
		var a := g.transform * g.get_aabb(); box = a if p.many.is_empty() else box.merge(a)
		p.many.append(g.get_instance()); p.at.append(g.transform)
	p.mid = box.get_center(); p.r = box.size.length() * 0.5; p.kids = -1 if of.is_empty() else n.get_child_count()
	return p

static func mesh_of(g: Node) -> Mesh:
	if g is MeshInstance3D: return (g as MeshInstance3D).mesh
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: return (g as MultiMeshInstance3D).multimesh.mesh
	return null

## the pieces that crossed the view fast in the frame just drawn, or a moment ago
func pick(of: Array, eye: Vector3, dt: float) -> Array[Piece]:
	var o: Array[Piece] = []; var i := 0
	for p: Piece in of:
		i += 1
		if p.hold <= 0 and (i + _n) % EVERY != 0: continue
		if not is_instance_valid(p.g) or not p.g.is_inside_tree() or (p.kids >= 0 and p.g.get_child_count() != p.kids): continue
		var x := p.g.get_global_transform_interpolated(); var was := p.last
		var ago := maxi(_n - p.n, 1); p.n = _n
		if ago > EVERY and p.fast > 0.0: p.last = x; p.hold = 0; continue      # (not looked at for a while: no telling how fast it is)
		if x == was and p.hold <= 0 and p.fast > 0.0: continue
		p.last = x
		# how far its farthest corner went at most: its middle's way plus its turn (or squash)
		var d := (x * p.mid).distance_to(was * p.mid) + p.r * maxf((x.basis.x - was.basis.x).length(), maxf((x.basis.y - was.basis.y).length(), (x.basis.z - was.basis.z).length()))
		if p.fast <= 0.0 or d > p.fast * maxf(dt, 0.001) * ago * (x * p.mid).distance_to(eye): p.hold = HOLD
		else: p.hold -= 1
		if p.hold > 0 and p.g.is_visible_in_tree(): o.append(p); stats[p.kind] = int(stats.get(p.kind, 0)) + 1
	return o

## (static, so the bench draws with the very same code)
static func refresh(go: Array[Piece], scenario: RID) -> void:
	if go.is_empty(): return
	for p in go: _put(p, p.last.translated(AWAY))
	RenderingServer.instances_cull_aabb(AABB(-AWAY, Vector3.ONE * 0.01), scenario)      # (makes the engine take the moves in now, and not together with the next ones)
	for p in go: _put(p, p.last)

static func _put(p: Piece, x: Transform3D) -> void:
	if p.kids < 0: RenderingServer.instance_set_transform((p.g as GeometryInstance3D).get_instance(), x)
	for i in p.many.size(): RenderingServer.instance_set_transform(p.many[i], x * p.at[i])
