extends Node3D
## g752 (`--no-g752` = off, PC only): the junkyard's painted wear lies on what is drawn, not in the air.
##  - tyre tracks: look68 found their height with a ray, so where a crate or a gate stands over the lane a strip hung 0.8 to 3 m up.
##    A strip that is not on the lane's floor, or whose corners have nothing under them, is left out;
##  - rust streaks, dark wall feet and panel seams: flat cards on the walls' boxes, while the drawn scrap lies up to 0.7 m behind them.
##    With the PC renderer they are Decals now, at the same places, sizes and colours, so they follow the scrap's shape. They go straight
##    to the RenderingServer (as g662's do: decal358 cuts floor stains down to a flat slab). Characters are not on layer 1, so stay clean;
##  - rust and scrap up close: the pitted relief every junk, crane yard and garden metal shares was a 256 px picture with nothing finer
##    than 2 cm, so it read as soft lumps. textures/g752/pit.png is the same pattern (same noise, seed and scale) at 1024 px with two
##    finer layers, and the rust patches on the junk blocks end in flakes within 8 m (shaders/kitbash.gdshader).
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g752")
const DEEP := 0.75          # how far behind its card a stain still lands
const OUT := 0.05           # and how far in front of it (more, and it marks the loose plates that hang before the wall)
const FAR := 36.0           # gone at this distance, in metres
const KINDS := ["decal_streak", "decal_seam"]
static var _wait: Array = []        # [texture, card, colour, its mesh's middle] of the level being built
var rids: Array[RID] = []

static func on() -> bool: return ON and Device.tier() == "pc"
static func paints() -> bool: return on() and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

static func sharp() -> bool: return on() and not Device.lite()

## the finer relief, or null = junk_kit makes the old one
static func pit() -> Texture2D: return load("res://textures/g752/pit.png") if sharp() else null

## is a floor strip `xf` (1 x 1, look68's _flat) at the height `y` with floor under all of it? `ray` = look68._ray
static func lies(xf: Transform3D, y: float, ray: Callable) -> bool:
	if not on(): return true
	for c: Vector2 in [Vector2.ZERO, Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		var p := xf * Vector3(c.x, 0, c.y)
		var h: Dictionary = ray.call(p + Vector3(0, 3, 0), p - Vector3(0, 2, 0))
		if h.is_empty() or absf(h.position.y - y) > 0.08: return false
	return true

## takes one of look68's batches of wall stains; false = draw the cards as before
static func take(kind: String, mat: Material, mesh: QuadMesh, xfs: Array, cols: Array) -> bool:
	if not paints() or not KINDS.has(kind): return false
	for i in xfs.size(): _wait.append([(mat as BaseMaterial3D).albedo_texture, xfs[i], cols[i], mesh.center_offset])
	return true

static func place(parent: Node3D) -> void:
	if _wait.is_empty(): return
	var n: Node3D = load("res://scripts/level/g752/g752.gd").new(); n.name = "G752"; parent.add_child(n)

func _ready() -> void:
	for w: Array in _wait: _add(w[0], w[1], w[2], w[3])
	_wait.clear()

func _add(tex: Texture2D, card: Transform3D, col: Color, mid: Vector3) -> void:
	var RS := RenderingServer
	var out := card.basis.z.normalized()        # the card faces out of the wall; a decal looks down its own -y
	var d := RS.decal_create()
	RS.decal_set_size(d, Vector3(card.basis.x.length(), DEEP + OUT, card.basis.y.length()))
	RS.decal_set_texture(d, RS.DECAL_TEXTURE_ALBEDO, tex.get_rid())
	RS.decal_set_modulate(d, col); RS.decal_set_albedo_mix(d, 1.0)
	RS.decal_set_cull_mask(d, 1); RS.decal_set_normal_fade(d, 0.45)
	RS.decal_set_fade(d, 0.05, 0.05)
	RS.decal_set_distance_fade(d, true, FAR - 10.0, 10.0)
	var inst := RS.instance_create2(d, get_world_3d().scenario)
	RS.instance_set_transform(inst, Transform3D(Basis(card.basis.x.normalized(), out, -card.basis.y.normalized()), card * mid + out * (OUT - DEEP) * 0.5))
	rids.append(inst); rids.append(d)

func _exit_tree() -> void:
	for r in rids: RenderingServer.free_rid(r)
	rids.clear()
