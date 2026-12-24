extends Node
## g750 (`--no-g750` = off; PC only): bare and painted steel wears the way the shipping containers do.
## A census of the level's metals (manager/g750/report.md) found some 15,000 m2 of cranes, girders, masts, pylons, spools and
## railings in one even gloss, next to containers, scrap and bots that chip and rust. They all come out of Mats.metal() or tex143's
## table, so those hand their materials to add(). They get one shared set (art/g750_textures.py): rust in the containers' browns,
## stains below it, pits, scratches, and roughness and metal that follow. Rust is no longer shiny.
## Only textures and numbers change on materials that are there already: no new nodes, materials, draws or shaders.
## The tint of dark steel is raised by K and its texture is that much darker, so that rust can be lighter than the steel.
## Because of that it is done after the level's passes have read the colours (as tex143 finishes) and undone when the level goes;
## tint() gives a steel's plain colour in between.
const ME := preload("res://scripts/level/g750/g750.gd")
const K := 2.5                 # the same as in art/g750_textures.py
const PALE := 0.11             # linear brightness from which the light set is used
const PER_M := 0.5             # the set holds 2 x 2 repeats of the old one
const T := "res://textures/paint_steel_"
const KEEP := ["albedo_color", "albedo_texture", "roughness_texture", "metallic_texture", "metallic_texture_channel", "normal_texture", "detail_albedo", "detail_normal", "uv1_scale"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g750") and preload("res://scripts/device.gd").tier() == "pc" and not preload("res://scripts/device.gd").lite()

static var _all := {}          # material instance id -> weak reference (many are kept by their makers from level to level)
static var _live := false      # the level is up: later ones are done at once
static var _undo := {}         # material instance id -> [material, its own values]
static var _white: ImageTexture
static var _tex := {}

## a steel from Mats.surface("paint", ..)
static func add(m: StandardMaterial3D) -> StandardMaterial3D:
	if ON and m.albedo_texture != null and not _all.has(m.get_instance_id()):
		_all[m.get_instance_id()] = weakref(m)
		if _live: _wear(m)
	return m

## t1111: `c` was copied from `m` (swim579). If `m` is a steel still waiting for its wear, `c` waits with it; a worn one was copied worn
static func copied(m: Material, c: Material) -> void:
	if ON and _all.has(m.get_instance_id()) and not _undo.has(m.get_instance_id()): add(c as StandardMaterial3D)

## the colour the steel had before
static func tint(m: BaseMaterial3D) -> Color:
	var u = _undo.get(m.get_instance_id())
	return u[1][0] if u != null else m.albedo_color

static func _wear(m: StandardMaterial3D) -> void:
	var id := m.get_instance_id()
	if _undo.has(id): return
	_undo[id] = [m, KEEP.map(func(p: String): return m.get(p))]
	var c := m.albedo_color.srgb_to_linear()
	var pale := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b > PALE
	if not pale: m.albedo_color = Color(c.r * K, c.g * K, c.b * K).linear_to_srgb()
	m.albedo_texture = _tex["light" if pale else "dark"]
	m.roughness_texture = _tex.rm
	m.metallic_texture = m.roughness_texture; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.normal_texture = _tex.normal
	if m.detail_enabled:       # wall90's grime is part of the set; its layer stays on, or the shader would be another one
		if _white == null:
			var im := Image.create(4, 4, true, Image.FORMAT_RGB8); im.fill(Color.WHITE); _white = ImageTexture.create_from_image(im)
		m.detail_albedo = _white; m.detail_normal = m.normal_texture
	m.uv1_scale *= PER_M

static func install(L: Node3D) -> void:
	if not ON: return
	for f in ["dark", "light", "rm", "normal"]: if not _tex.has(f): _tex[f] = load(T + f + ".png")      # read while the level loads
	var n := ME.new(); n.name = "G750"; L.add_child(n)

func _process(_dt: float) -> void:
	var t := get_parent().get_node_or_null("Tex143")
	if t != null and t.is_processing(): return
	set_process(false)
	_live = true
	for id: int in _all.keys():
		var m: StandardMaterial3D = _all[id].get_ref()
		if m != null: _wear(m)
		else: _all.erase(id)
	if OS.get_cmdline_user_args().has("--g750-log"): print("[g750] %d steels worn, %d with the light set" % [_undo.size(), _undo.values().filter(func(u): return u[0].albedo_texture.resource_path.ends_with("light.png")).size()])

func _exit_tree() -> void:
	_live = false
	for u: Array in _undo.values():
		for i in KEEP.size(): (u[0] as StandardMaterial3D).set(KEEP[i], u[1][i])
	_undo.clear()
