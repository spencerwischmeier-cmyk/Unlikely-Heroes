extends Node
## Phones only: the HUD's corner panels (hull, objective, sprockets, collectibles, weapon, wave counter,
## "saved", the button prompt) are drawn in code from dozens of polygons, arcs and outlines each, and the
## compatibility renderer gives every polygon its own draw call: about 500 draws a frame for panels that
## change a few times a second. On phones they are drawn into one transparent off-screen layer that is
## redrawn only when one of them redraws, moves or hides, and the screen shows that layer as one picture.
## The panels look and are laid out exactly as before (the layer is screen sized, at the screen's pixel
## density); the HUD redraws its slow panels together on the same frame here (hud.gd `sync_slow`).
## The fast, world-tracking parts (crosshair, threat arrows, markers, boss bar, banners, subtitles, toasts)
## stay as they are. `--no-phone-trim2` (or `--no-hud-cache`) turns it off.

const Device := preload("res://scripts/device.gd")
const PANELS := ["vitals", "objective", "wallet", "collect", "weapon", "waves", "saved", "prompt"]
const MAX_W := 2400          # layer pixel width cap (memory on very dense screens)

var sv: SubViewport
var layer_root: Control
var pic: TextureRect
var hud_root: Control
var n_updates := 0
var _log := false

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return Device.phone() and not a.has("--no-phone-trim2") and not a.has("--no-hud-cache")

func _ready() -> void:
	if not on(): queue_free(); return
	_log = OS.get_cmdline_user_args().has("--hud-cache-log")
	# the HUD builds its panels in its own _ready; wait for them
	for i in 600:
		if Game.hud and "root" in Game.hud and Game.hud.root is Control and Game.hud.root.is_inside_tree() and Game.hud.root.get_child_count() > 0: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if Game.hud == null or not ("root" in Game.hud): queue_free(); return
	_install()

func _install() -> void:
	var hud = Game.hud
	hud_root = hud.root
	sv = SubViewport.new(); sv.name = "HudCache"
	sv.transparent_bg = true; sv.disable_3d = true; sv.gui_disable_input = true
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	layer_root = Control.new(); layer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(layer_root)
	pic = TextureRect.new(); pic.name = "HudCachePicture"
	pic.texture = sv.get_texture()
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the layer holds colour already multiplied by its coverage (blended onto clear): show it that way
	var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	pic.material = m
	var first := -1
	var moved := 0
	for n in PANELS:
		var c = hud.get(n) if n in hud else null
		if not (c is Control) or c.get_parent() != hud_root: continue
		if first == -1 or c.get_index() < first: first = c.get_index()
		c.reparent(layer_root, false)
		(c as Control).draw.connect(_dirty.bind(n + " draw"))
		(c as Control).item_rect_changed.connect(_dirty.bind(n + " rect"))
		(c as Control).visibility_changed.connect(_dirty.bind(n + " visibility"))
		moved += 1
	if moved == 0: queue_free(); return
	hud_root.add_child(pic)
	hud_root.move_child(pic, maxi(first, 0))
	hud_root.resized.connect(_fit)
	get_window().size_changed.connect(_fit)
	_fit()
	_dirty("install")
	if "sync_slow" in hud: hud.sync_slow = true
	print("[hud-cache] %d HUD panels drawn through one cached layer" % moved)

## the layer matches the HUD's own size (its layout coordinates) at the window's pixel density
func _fit() -> void:
	if sv == null: return
	var base := hud_root.size
	if base.x < 1.0 or base.y < 1.0: return
	var px := Vector2(get_window().size)
	var k := clampf(px.x / base.x, 0.5, 3.0)
	if base.x * k > MAX_W: k = MAX_W / base.x
	sv.size = Vector2i(ceili(base.x * k), ceili(base.y * k))
	sv.size_2d_override = Vector2i(ceili(base.x), ceili(base.y))
	layer_root.position = Vector2.ZERO
	layer_root.size = base
	_dirty("fit")

var _last_f := -1
var _why := {}
func _dirty(why := "") -> void:
	if sv == null: return
	if _log: _why[why] = int(_why.get(why, 0)) + 1
	# set every time: the renderer drops back to "disabled" once it has drawn the layer
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var f := Engine.get_process_frames()
	if f != _last_f: _last_f = f; n_updates += 1

func _process(_dt: float) -> void:
	if not _log: set_process(false); return
	if Engine.get_process_frames() % 120 == 0: print("[hud-cache] layer redrawn on %d frames of %d " % [n_updates, Engine.get_process_frames()], _why)
