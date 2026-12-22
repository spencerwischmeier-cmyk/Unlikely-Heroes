extends Node
## g706: fast parts of the bots and the Crane Bot (wings, a darting hornet, a rolling ball, the jib on a sweep, the dropping magnet) leave no
## trail under TAA on the PC. Off with `--no-g706` or `--no-g661`; `--g706-log` prints what was treated. Numbers: manager/g706/report.md.
## Same idea as g661 (TAA takes a thing's pixels fresh when it hears they were off screen a frame ago), but with no shader: their
## materials change all the time (hit flash, fuse, tints), so a copy would have to follow every change. Instead, once a frame is
## drawn, the RenderingServer is told the piece is far away and then that it is back. The next frame is drawn with the piece where it belongs, and the
## engine takes "far away" for its last place. The node itself is never touched, and nothing is ever drawn away from its place.
const G661 := preload("res://scripts/level/g661/g661.gd")
const FAST := 0.2                # rad/s across the view; slower pieces keep TAA's smoothing
const HOLD := 6                  # frames a piece stays treated after it slowed down: a wing stops for a moment at each end of its beat
const AWAY := Vector3(0, 9000, 0)
const MANY := 20                 # meshes under one parent
const EVERY := 3                 # a slow piece is looked at every third frame
const RESCAN := 60               # frames between two looks at a bot's pieces
static var _args := OS.get_cmdline_user_args()
static var log_on := _args.has("--g706-log")

static func wanted() -> bool:
	if _args.has("--no-g706") or _args.has("--no-g661"): return false
	return _args.has("--g706-force") or G661.wanted()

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

var _bots := {}                  # instance id -> [frame of the last look, pieces]
var _n := 0
var stats := {}                  # kind -> frames x pieces treated
var us := 0                      # time spent
var most := 0
var busy := 0                    # most pieces in one frame

func _ready() -> void:
	RenderingServer.frame_post_draw.connect(_after)
	set_process(DisplayServer.get_name() == "headless"); process_priority = 4001      # (nothing is ever drawn there: tests)
	if _args.has("--g706-test"): add_child(load("res://scripts/level/g706/g706_test.gd").new())

func _process(_dt: float) -> void: _after()

func _exit_tree() -> void:
	RenderingServer.frame_post_draw.disconnect(_after)
	if log_on: print("[g706] ", stats, " most at once ", busy, ", worst ", most, " us, mean ", us / maxi(1, _n), " us a frame")

func _after() -> void:
	var vp := get_viewport(); var cam := vp.get_camera_3d() if vp else null
	if cam == null: return
	if not vp.use_taa and not _args.has("--g706-force"): return
	var t0 := Time.get_ticks_usec(); _n += 1
	var seen := {}
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		var id := b.get_instance_id(); seen[id] = true
		if not (b as Node3D).is_visible_in_tree(): continue
		if not _bots.has(id) or _n - _bots[id][0] >= RESCAN: _bots[id] = [_n, _pieces(b, _bots.get(id, [0, []])[1])]
	for id: int in _bots.keys(): if not seen.has(id): _bots.erase(id)
	var go := pick(cam.get_camera_transform().origin, get_process_delta_time())
	refresh(go, cam.get_world_3d().scenario)
	var u := Time.get_ticks_usec() - t0; us += u; most = maxi(most, u); busy = maxi(busy, go.size())

func _pieces(b: Node, old: Array) -> Array:
	var had := {}; for p: Piece in old: if is_instance_valid(p.g): had[p.g.get_instance_id()] = p
	var o := []; var under := {}
	for g: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if g.mesh == null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var m := g.get_active_material(0) if g.mesh.get_surface_count() > 0 else null
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue      # (writes no motion)
		under.get_or_add(g.get_parent(), []).append(g)
	for n: Node in under:
		if under[n].size() >= MANY and n is Node3D: o.append(_piece(b, had, n, under[n]))
		else: for g: MeshInstance3D in under[n]: o.append(_piece(b, had, g, []))
	return o

func _piece(b: Node, had: Dictionary, n: Node3D, of: Array) -> Piece:
	var p: Piece = had.get(n.get_instance_id())
	if p == null: p = Piece.new(); p.g = n; p.last = n.get_global_transform_interpolated(); p.n = _n; p.kind = String(b.call("kind")) if b.has_method("kind") else "?"
	var box := AABB(); p.many.clear(); p.at.clear()
	if of.is_empty(): box = (n as MeshInstance3D).mesh.get_aabb()
	for g: MeshInstance3D in of:
		if not g.visible: continue
		var a := g.transform * g.mesh.get_aabb(); box = a if p.many.is_empty() else box.merge(a)
		p.many.append(g.get_instance()); p.at.append(g.transform)
	p.mid = box.get_center(); p.r = box.size.length() * 0.5; p.kids = -1 if of.is_empty() else n.get_child_count()
	return p

## the pieces that crossed the view fast in the frame just drawn, or a moment ago
func pick(eye: Vector3, dt: float) -> Array[Piece]:
	var o: Array[Piece] = []; var i := 0
	for id: int in _bots:
		for p: Piece in _bots[id][1]:
			i += 1
			if p.hold <= 0 and (i + _n) % EVERY != 0: continue
			if not is_instance_valid(p.g) or not p.g.is_inside_tree() or (p.kids >= 0 and p.g.get_child_count() != p.kids): continue
			var x := p.g.get_global_transform_interpolated(); var was := p.last
			var ago := clampi(_n - p.n, 1, EVERY); p.n = _n
			if x == was and p.hold <= 0: continue
			p.last = x
			# how far its farthest corner went at most: its middle's way plus its turn (or squash)
			var d := (x * p.mid).distance_to(was * p.mid) + p.r * maxf((x.basis.x - was.basis.x).length(), maxf((x.basis.y - was.basis.y).length(), (x.basis.z - was.basis.z).length()))
			if d > FAST * maxf(dt, 0.001) * ago * (x * p.mid).distance_to(eye): p.hold = HOLD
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
	if p.kids < 0: RenderingServer.instance_set_transform((p.g as MeshInstance3D).get_instance(), x)
	for i in p.many.size(): RenderingServer.instance_set_transform(p.many[i], x * p.at[i])
