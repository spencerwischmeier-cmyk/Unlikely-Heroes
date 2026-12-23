extends SceneTree
## o735: saves the pictures plat173, wall90 and dock545 draw in code as files (see o735.gd).
## `godot --headless --path . -s res://scripts/level/o735/o735_draw.gd -- --no-o735 --no-load244`, then import.
const DIR := "res://textures/o735/"

func _initialize() -> void:
	var P = load("res://scripts/level/plat173/plat173_tex.gd")
	for kind: String in P.TILE:
		var o: Dictionary = P.tex(kind)
		for k: String in o: _save("plat_%s_%s" % [kind, k], o[k])
	var W = load("res://scripts/level/wall90/wall90.gd")
	W._build(); _save("grime_a", W._tx["a"]); _save("grime_n", W._tx["n"])
	var D = load("res://scripts/level/dock545/dock545.gd")
	D._rubber(StandardMaterial3D.new()); _save("rubber_a", D._cache.rubber[0]); _save("rubber_n", D._cache.rubber[1])
	quit()

func _save(name: String, t: Texture2D) -> void:
	var im := t.get_image(); im.clear_mipmaps(); im.convert(Image.FORMAT_RGB8)
	print("%s %s %d" % [name, im.get_size(), im.save_png(DIR + name + ".png")])
