extends RefCounted
## o801 (PC only, `--no-o801` = the old way): less work in the first second after a load. Same results.
##   mat362     a texture is read back and unpacked only where the paint is light enough for its average to matter (157 ms in two frames)
##   vis268     the ship lists are searched by name; it fetched every node of the level and compared names itself (44 ms)
##   under500   its second walk through the level, for the engines, goes on a few ms a frame (79 ms; behind the loading screen)
##   crowd      the walk grid's rays without the look-ups by name in every cell
const SLICE_US := 4000
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o801") and preload("res://scripts/device.gd").tier() == "pc"

## mat362 needs a texture's average colour: unpacking a 2048 px texture for it takes 5-20 ms. AVG holds the averages mat362 worked out itself,
## under a fingerprint of the texture's small mip levels, so a changed texture doesn't match and is worked out as before.
## Write the table again after changing many textures: `--headless … --no-title --no-bots --no-cutscenes --quality=pc --o801-bake` (about 90 s).
const AVG := preload("res://scripts/level/o801/averages.gd").AVG
static var baking := OS.get_cmdline_user_args().has("--o801-bake")
static var baked := {}

static func print_of(img: Image) -> int:      # 0: no small mip levels to go by
	if not img.is_compressed() or not img.has_mipmaps(): return 0
	var lv := 0
	while lv < img.get_mipmap_count() and mini(img.get_width() >> lv, img.get_height() >> lv) > 64: lv += 1
	return hash([img.get_width(), img.get_height(), img.get_format(), img.get_data().slice(img.get_mipmap_offset(lv))])

## the average of `img` if it is in the table, else null
static func average(img: Image) -> Variant:
	return AVG.get(print_of(img)) if ON and not baking else null

static func note(img: Image, c: Color, path: String) -> void:
	var k := print_of(img)
	if baking and k != 0: baked[k] = [c, path.get_file()]

## o1051: the citizens' clothes are picked by dice, so one run never meets them all: they go in from the disk. Averages the run didn't meet stay.
const LOOKS := "res://models/citizens/looks/"
static func write(by: Node) -> void:
	for n in ResourceLoader.list_directory(LOOKS):
		if n.match("*cit_*_?.webp"): by._avg(load(LOOKS + n))
	for k in AVG: if not baked.has(k): baked[k] = [AVG[k], "from the table before"]
	var f := FileAccess.open("res://scripts/level/o801/averages.gd", FileAccess.WRITE)
	f.store_string("extends RefCounted\n## written by `--o801-bake` (o801.gd): fingerprint of a texture -> its average colour as mat362 works it out\nconst AVG := {\n")
	for k in baked: f.store_string("\t%d: Color(%s, %s, %s),      # %s\n" % [k, String.num(baked[k][0].r, 9), String.num(baked[k][0].g, 9), String.num(baked[k][0].b, 9), baked[k][1]])
	f.store_string("}\n"); f.close(); print("[o801] wrote ", baked.size(), " averages")
