extends RefCounted
## hoop502 (`--no-hoop502`, PC only): market props whose round parts were built the wrong way round. The kit's ring stands upright unless it
## is turned, and art/market_kit.py forgot to: iron hoops, basket coils, sack rims and jar bands stood on end, basket handles, jar handles
## and window arches lay flat, the handcarts' rims ran across their spokes, and the necks of the leaning sacks hung in the air. Each part is
## turned about its own middle ahead of time (hoop502_bake.gd) and swapped into the shipped models before the level is built. Nothing is
## added, moved about the level or recoloured. A model that no longer matches its baked file is left as imported.
## The baked files sit in models/citizens/looks because web/build.sh already leaves that folder out.
const DIR := "res://models/citizens/looks/hoop502_%s.res"
const MODELS := ["mk_barrel", "mk_barrels", "mk_baskets", "mk_handcart", "mk_handcart_tipped", "mk_house_c", "mk_house_d", "mk_jars",
	"mk_lamp_post", "mk_produce_table", "mk_rug_rolls", "mk_sacks", "mk_spice_sacks", "mk_stall_cloth", "mk_stall_collapsed",
	"mk_stall_fruit", "mk_stall_pots", "mk_stall_spice"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hoop502") and preload("res://scripts/device.gd").tier() == "pc"
static var _keep: Array = []      # the meshes stay loaded, or a second level load would bring the old ones back

static func warm() -> void:
	if not ON or not _keep.is_empty(): return
	var t0 := Time.get_ticks_usec(); var done := 0; var swap := 0
	for k: String in MODELS:
		if not ResourceLoader.exists(DIR % k): continue
		var m := mesh_of(k)
		if m == null: continue
		_keep.append(m)
		var b := load(DIR % k)
		var t1 := Time.get_ticks_usec()
		if apply(m, b): done += 1
		swap += Time.get_ticks_usec() - t1
	if _keep.is_empty(): _keep.append(null)
	if OS.get_cmdline_user_args().has("--hoop502-log"):
		print("[hoop502] %d of %d props put right: %.1f ms with loading, %.1f ms swapping" % [done, MODELS.size(), (Time.get_ticks_usec() - t0) / 1000.0, swap / 1000.0])

static func mesh_of(k: String) -> ArrayMesh:
	var p := "res://models/market/%s.glb" % k
	if not ResourceLoader.exists(p): return null
	var n := (load(p) as PackedScene).instantiate()
	var l := n.find_children("*", "MeshInstance3D", true, false)
	var m: ArrayMesh = l[0].mesh as ArrayMesh if l.size() == 1 else null
	n.free()
	return m

static func print_of(m: ArrayMesh) -> int:
	var h := []
	for s: Dictionary in m.get("_surfaces"): h.append(hash(s.vertex_data))
	return hash(h)

## the baked file holds, for each surface that changed, its vertex data and bounds; triangles, UVs, materials and distance levels stay
static func apply(m: ArrayMesh, baked: Resource) -> bool:
	if print_of(m) != int(baked.get_meta("print", 0)): return false
	var ss: Array = m.get("_surfaces"); var ch: Dictionary = baked.get_meta("surfaces")
	for i: int in ch:
		ss[i].vertex_data = ch[i][0]; ss[i].aabb = ch[i][1]
	m.shadow_mesh = null
	m.set("_surfaces", ss)
	return true
