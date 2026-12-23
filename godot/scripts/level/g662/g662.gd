extends Node
## g662 (`--no-g662` = off, PC only): the rain that left the puddles wet more than the floor. Quietly:
##  - what stands beside a puddle (walls, posts, crates) is damp up to knee height on that side;
##  - thin drip streaks run down bare walls from the small ledges over them;
##  - a broken line of drips lies on the floor under the front edge of awnings.
## Stains only: projected onto whatever is drawn there (Decals, which only the Forward+ renderer has), so nothing is added to the
## level, nothing can hang in the air when a prop moves, and no node is made: they go straight to the RenderingServer, where
## decal358 (which cuts floor stains down to a flat slab) doesn't see them. Characters are not on layer 1 (decal358), so stay dry.
const Device := preload("res://scripts/device.gd")
const S := preload("res://scripts/level/g662/g662_spots.gd")
const G845 := preload("res://scripts/level/g845/g845.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g662")
const WET := Color(0.02, 0.022, 0.028)   # what the stain is mixed towards
const FAR := 26.0                        # gone at this distance, in metres
const TALL := 0.55                       # how far up the damp climbs
var rids: Array[RID] = []
var _tex := {}

static func active() -> bool: return ON and Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8); img.fill(Color(1.0, 0.3, 0.0))      # full light, smooth, not metal: wet
	_tex.wet = ImageTexture.create_from_image(img)
	for k in ["base", "line", "streak0", "streak1", "streak2"]: _tex[k] = load("res://textures/g662/%s.png" % k)
	for i in range(0, S.LEDGE.size(), 6):
		if G845.ON and G845.NO_LEDGE.has(i / 6): continue
		var n := Vector3(sin(S.LEDGE[i + 3]), 0, cos(S.LEDGE[i + 3])); var l := S.LEDGE[i + 4]
		# across the wall, out of it, down it
		_add("streak%d" % (i / 6 % 3), Transform3D(Basis(n.cross(Vector3.DOWN), n, Vector3.DOWN), _at(S.LEDGE, i, G845.LEDGE) - Vector3(0, l * 0.5, 0)), Vector3(S.LEDGE[i + 5], 0.16, l), 0.52, 0.6)
	for i in range(0, S.LINE.size(), 6):
		if G845.ON and G845.NO_LINE.has(i / 6): continue
		_add("line", Transform3D(Basis(Vector3.UP, S.LINE[i + 3]), _at(S.LINE, i, G845.LINE)), Vector3(S.LINE[i + 4], 0.16, S.LINE[i + 5]), 0.8, 0.6)
	for i in range(0, S.BASE.size(), 6):
		# from just over the floor up: the floor round a puddle has its own damp edge (g654). No normal fade: it is there for the sides
		_add("base", Transform3D(Basis(Vector3.UP, S.BASE[i + 3]), _at(S.BASE, i) + Vector3(0, 0.03 + TALL * 0.5, 0)), Vector3(S.BASE[i + 4] * 3.6, TALL, S.BASE[i + 5] * 3.6), G845.DAMP if G845.ON else 0.8, 0.0)

func _at(a: Array[float], i: int, moved := {}) -> Vector3:
	if G845.ON and moved.has(i / 6): return moved[i / 6]
	return Vector3(a[i], a[i + 1], a[i + 2])

func _add(tex: String, xf: Transform3D, size: Vector3, strength: float, normal_fade: float) -> void:
	var RS := RenderingServer
	var d := RS.decal_create()
	RS.decal_set_size(d, size)
	RS.decal_set_texture(d, RS.DECAL_TEXTURE_ALBEDO, (_tex[tex] as Texture2D).get_rid())
	RS.decal_set_texture(d, RS.DECAL_TEXTURE_ORM, (_tex.wet as Texture2D).get_rid())
	RS.decal_set_modulate(d, Color(WET, strength)); RS.decal_set_albedo_mix(d, 1.0)
	RS.decal_set_cull_mask(d, 1); RS.decal_set_normal_fade(d, normal_fade)
	RS.decal_set_fade(d, 0.9 if tex == "base" else 0.3, 0.001 if tex == "base" else 0.3)
	RS.decal_set_distance_fade(d, true, FAR - 6.0, 6.0)
	var inst := RS.instance_create2(d, get_viewport().find_world_3d().scenario)
	RS.instance_set_transform(inst, xf)
	rids.append(inst); rids.append(d)

## dev stills
func show_all(on: bool) -> void:
	for i in range(0, rids.size(), 2): RenderingServer.instance_set_visible(rids[i], on)

func _exit_tree() -> void:
	for r in rids: RenderingServer.free_rid(r)
	rids.clear()
