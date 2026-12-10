extends RefCounted
## hud202: late file. HUD and menu crispness on the PC tier. The HUD, the menus and their icons are drawn in code
## (ui/hud_draw.gd polygons and lines) and had no 2D anti-aliasing, so every badge ring, panel corner and gauge
## edge stair-stepped (worst at 1080p; text was already sharp: dynamic fonts re-rasterised at the stretch scale).
## This turns on 4x MSAA for the 2D canvas of the main window on PC only (phone / web unchanged; 3D AA untouched).
## `--no-hud202` = off. The settings footer fix (BACK running under RESET TAB) is in systems/menus.gd.
const Device := preload("res://scripts/device.gd")

static func build(_L) -> void:
	if OS.get_cmdline_user_args().has("--no-hud202") or Device.tier() != "pc" or Device.lite(): return   # (gl_compatibility has no 2D MSAA)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.msaa_2d = Viewport.MSAA_4X
