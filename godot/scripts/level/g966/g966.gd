extends Node
## g966 (`--no-g966` leaves it out; PC, Forward+): no glowing blobs around far props while they thin out, with 4x MSAA on.
## With 4x MSAA a pixel at the edge of a triangle is worked out for a spot just outside it. On tiny far triangles of rounded parts that spot is
## many triangle widths away, and the weights that mix a triplanar material's three pictures are far off with it. With three slightly
## different values the roughness came out below zero, which has no reflection: one pixel turned infinitely bright, and the bloom made a
## blob of about 60 pixels of it, coming and going as the camera moved (terrace lamp posts, dock masts, lanterns on the routes ...). It
## shows only while the engine's own fade runs: a solid thing's roughness is kept above zero by the engine.
## So the roughness pictures of those materials get one even value in their small, far-away versions (32 pixels and less become equal to the
## average). Whatever the weights are then, the mix is that value. Up close they are the same picture. No new shader look, no new object.
## Nothing happens until 4x MSAA is on, a player's own pick (settings: ANTI-ALIASING). The presets' 2x (pc126) was clean on every group
## measured: its sample points lie closer to the pixel's middle.
const EVEN_FROM := 32        # px: this version of the picture and the smaller ones are one value
const SLICE_US := 1000       # of looking through the level, a frame
const START := 21.0          # s, the level has its groups by then
const MAX_WAIT := 260.0      # s, for g877 (it goes through the same groups)

static var _even := {}       # path of a picture -> its copy with even far versions (kept over a reload)
var done := false
var n := {materials = 0, pictures = 0}

func _ready() -> void:
	_run()

func _wait(s: float) -> bool: return await preload("res://scripts/level/flake265/flake265.gd").wait(self, s)
func _frame() -> bool: return await preload("res://scripts/level/flake265/flake265.gd").frame(self)

func _run() -> void:
	if not await _wait(START): return
	var t := START
	while true:
		var other := get_parent().get_node_or_null(^"G877")
		if get_tree().root.msaa_3d >= Viewport.MSAA_4X and (other == null or other.done or t > MAX_WAIT): break
		t += 2.0
		if not await _wait(2.0): return
	var stack: Array[int] = [get_parent().get_instance_id()]      # ids: a node may be freed between two frames
	var us := Time.get_ticks_usec()
	while not stack.is_empty():
		if Time.get_ticks_usec() - us > SLICE_US:
			if not await _frame(): return
			us = Time.get_ticks_usec()
		var q := instance_from_id(stack.pop_back()) as Node
		if q == null: continue
		for c in q.get_children(): stack.append(c.get_instance_id())
		if q is MeshInstance3D or q is MultiMeshInstance3D: _take(q)
	if OS.get_cmdline_user_args().has("--g966-log"): print("[g966] ", n)
	done = true

func _take(g: GeometryInstance3D) -> void:
	if g.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF or g.visibility_range_end <= 0.0: return
	var one := g as MeshInstance3D
	var mm := g as MultiMeshInstance3D
	var me: Mesh = one.mesh if one else (mm.multimesh.mesh if mm.multimesh else null)
	if me == null: return
	for s in me.get_surface_count():
		var m: Material = g.material_override
		if m == null and one: m = one.get_surface_override_material(s)
		if m == null: m = me.surface_get_material(s)
		_even_out(m as BaseMaterial3D)

func _even_out(m: BaseMaterial3D) -> void:
	if m == null or not m.uv1_triplanar or m.roughness_texture == null: return
	var path := m.roughness_texture.resource_path
	if path == "" or m.roughness_texture is ImageTexture: return      # (one of ours already)
	if not _even.has(path):
		_even[path] = even(m.roughness_texture)
		n.pictures += 1
	if _even[path] == null: return
	m.roughness_texture = _even[path]
	n.materials += 1

## a copy whose versions of EVEN_FROM pixels and less are all the smallest one's value (works on compressed pictures too: blocks repeat)
static func even(tex: Texture2D) -> ImageTexture:
	var im := tex.get_image()
	if im == null or not im.has_mipmaps(): return null
	var last := im.get_mipmap_count()
	var from := 0
	while from < last and maxi(im.get_width(), im.get_height()) >> from > EVEN_FROM: from += 1
	var data := im.get_data()
	var one := data.slice(im.get_mipmap_offset(last))
	for i in range(im.get_mipmap_offset(from), data.size()): data[i] = one[(i - im.get_mipmap_offset(from)) % one.size()]
	var out := ImageTexture.create_from_image(Image.create_from_data(im.get_width(), im.get_height(), true, im.get_format(), data))
	out.set_path_cache(tex.resource_path)
	return out
