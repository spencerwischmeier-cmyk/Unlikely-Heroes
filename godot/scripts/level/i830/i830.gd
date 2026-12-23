extends RefCounted
## i830 (level 1, PC tier; `--no-i830` = off, phones: off): shots and steps on the floors that changed on 12-23.
##   steel    g750's worn steel is a new picture (paint_steel_*), and step204 knows painted steel by its picture's name: beams, rails and
##            decks in it stepped like the island's floor (stone, wood). name() gives the picture its old name again.
##   floors   a bolt into a floor asked for the smallest box round the hit, and since the static batcher joins small steel into flat meshes
##            as wide as the arena, that box was often steel: concrete rang and sparked. floor_at() asks what the footsteps ask.
##   grates   the arena's six floor grates are steel over slag: they ring, and a scorch mark no longer floats over the gaps.
## No sounds or effects of its own, nothing per frame.
const Device := preload("res://scripts/device.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i830")
static var _grates: Array[int] = []        # instance ids of the grates' markers (areas move after they are built, and take them along)
const GRATE := Vector2(3.0, 2.0)
## footstep set -> what weapon_feel answers
const SHOT := { concrete = "stone", tile = "stone", stone = "stone", metal = "metal", wood = "wood", grass = "grass", gravel = "gravel" }

static func usable() -> bool: return on and not Device.lite()

## step204._key: the name of a texture, as the lookups know it
static func name(tex: String) -> String:
	return "paint" if on and tex.begins_with("paint_steel_") else tex

## areas/yard.gd: a grate with its middle at `at` on the floor
static func grate(L: Node3D, at: Vector3) -> void:
	if not usable(): return
	_grates = _grates.filter(func(id: int): return is_instance_id_valid(id))
	var m := Marker3D.new(); m.name = "I830Grate"; m.position = at; L.add_child(m)
	_grates.append(m.get_instance_id())

static func on_grate(p: Vector3) -> bool:
	if not usable(): return false
	for id in _grates:
		var m := instance_from_id(id) as Marker3D
		if m == null or not m.is_inside_tree(): continue
		var d := p - m.global_position
		if absf(d.x) < GRATE.x * 0.5 and absf(d.z) < GRATE.y * 0.5 and absf(d.y) < 0.15: return true
	return false

## the surface of the floor a shot hit at `p` with normal `n`, or "" (a wall, a prop: the old rules)
static func floor_at(col: Object, p: Vector3, n: Vector3) -> String:
	if not usable() or n.y < 0.7: return ""
	if on_grate(p): return "metal"
	const F := preload("res://scripts/level/surf221/surf221.gd")
	var set: String = String(F.cover_at(p).get("set", ""))
	if set == "":
		set = F.slab_at(p)
		if set == "": return ""
		var copy := F._ground_copy(col)
		if copy != "": set = copy
	return SHOT.get(set, "")
