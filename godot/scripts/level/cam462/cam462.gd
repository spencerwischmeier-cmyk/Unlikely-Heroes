extends Node
## cam462 (H262, beta pass 65; `--no-cam462` = off, PC only like body414): Vesk's head and gun fade at the lens like his body.
## Beta 65's near-black boss frame (310) was Vesk himself: with a stack squeezing the boom in, player.gd/body414's near
## dither turned his body see-through, but the dome glass (hero_dome_glass shader, rim alpha 0.75), the face inside it
## (hero_eye / hero_lid shaders and two small plain pieces) and the held gun have no distance fade, so from inside 0.5 m
## the dark glass rim and the face filled the picture. Each of those pieces now fades by its own distance from the lens
## over the same range the body's dither uses at that moment (body414's min/max, else player.gd's 0.45..1.15 m):
## the glass through its own alpha (a near_a uniform, 1 = unchanged), the rest through GeometryInstance3D.transparency.
## Further from the lens than the range's far end: untouched.
static var ON := not OS.get_cmdline_user_args().has("--no-cam462")
const Device := preload("res://scripts/device.gd")
const GLASS := "hero_dome_glass"
const HIDE_K := 0.7                # past this, a face/gun piece is taken off the lens's layers (lens_hide, cam146's counted hide):
                                   # instance transparency does not draw on the Compatibility renderer the beta records with
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
var faded := 0                     # frames with any piece faded (logger/probe)
var _pl: Node = null
var _pieces: Array = []            # [GeometryInstance3D, is_glass]
var _k := {}                       # instance id -> last value written

func _ready() -> void:
	process_priority = 1700        # after the rig (and pc127 at 1000, jitter263 at 1500)
	if Device.phone(): set_process(false)

func _bind(pl: Node) -> void:
	_pl = pl; _pieces = []; _k = {}
	var sk := pl.find_child("Skeleton3D", true, false)
	var roots: Array = []
	if sk: for c in sk.get_children(): if c is BoneAttachment3D: roots.append(c)
	roots.append_array(pl.find_children("Wpn_*", "", true, false))
	for r in roots:
		for g in (r as Node).find_children("*", "GeometryInstance3D", true, false):
			if g is MeshInstance3D:
				var m := (g as MeshInstance3D).material_override
				var glass: bool = m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.get_file().begins_with(GLASS)
				_pieces.append([g, glass])

static var O985 := not OS.get_cmdline_user_args().has("--no-o985")
static var CHECK985 := OS.get_cmdline_user_args().has("--o985-check")      # looks anyway and counts what a skipped look would have missed
const REACH := 2.8               # m from his middle to the furthest corner of any piece or gun (2.14 measured)
var _some := true                # something was faded at the last full look
var checks985 := 0
var misses985 := 0

func _process(_dt: float) -> void:
	var pl = Game.player
	var cam := get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null: return
	if pl != _pl or _pieces.is_empty() or not is_instance_valid(_pieces[0][0]): _bind(pl)
	var mn := 0.45; var mx := 1.15
	var b := Game.level.get_node_or_null("Body414") if Game.level else null
	if b and "_fmin" in b: mn = float(b.get("_fmin")); mx = float(b.get("_fmax"))
	var c := cam.global_position
	# o985: nothing of his reaches further than REACH from his middle, so a lens beyond that and the fade range fades nothing.
	# One full look after the last fade puts everything back first.
	var far: bool = O985 and not _some and c.distance_squared_to((pl as Node3D).global_position + Vector3(0, 1.0, 0)) > (mx + REACH) ** 2
	if far and not CHECK985: return
	var any := false
	for e in _pieces:
		var g: GeometryInstance3D = e[0]
		if not is_instance_valid(g): continue
		var k := 0.0
		if g.is_visible_in_tree():
			var box: AABB = g.global_transform * (g as MeshInstance3D).get_aabb()
			var q := Vector3(clampf(c.x, box.position.x, box.end.x), clampf(c.y, box.position.y, box.end.y), clampf(c.z, box.position.z, box.end.z))
			k = clampf((mx - c.distance_to(q)) / maxf(mx - mn, 0.05), 0.0, 1.0)
		var id := g.get_instance_id()
		if k > 0.0: any = true
		var was := float(_k.get(id, 0.0))
		if absf(k - was) < 0.02 and (k > 0.0 or was == 0.0): continue
		_k[id] = k
		if e[1]: ((g as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("near_a", 1.0 - k)
		else:
			g.transparency = k
			var hid := g.has_meta(&"c462_hid")
			if k >= HIDE_K and not hid: g.set_meta(&"c462_hid", true); LH.hide(g)
			elif k < HIDE_K - 0.1 and hid: g.remove_meta(&"c462_hid"); LH.show(g)
	_some = any
	if far:
		checks985 += 1
		if any: misses985 += 1
		if checks985 % 1000 == 0: print("[o985] cam462: %d looks skipped, %d of them would have faded something" % [checks985, misses985])
	if any: faded += 1
