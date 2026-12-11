extends RefCounted
## firstrun281: what a first-time PC player gets. `--no-firstrun281` turns it off.
## Settings that have never been saved (no settings.cfg, or one from before the PC settings) used to start every PC
## the same: a 1600x900 window and the ULTRA preset. That window was bigger than a 1366x768 or 1280x800 laptop screen
## (cut off, title bar under the taskbar) and a small box in the middle of a 4K or ultrawide monitor (42-47% of its
## width), and ULTRA (full SDFGI, SSAO + SSIL, volumetric fog) is far beyond an integrated GPU. Now, for those keys only
## and only until the player saves settings:
##  - window: the largest of the menu's own window sizes that takes at most 85% of the screen's usable width and height,
##    centred (1080p keeps 1600x900; 1440p and 21:9 get 1920x1080, 4K 3200x1800). A screen too small for any of them
##    (laptops under 1600x900) starts BORDERLESS at the screen's own resolution, with the largest window size that fits
##    kept for WINDOWED.
##  - quality: an integrated GPU starts on MEDIUM, a software one on LOW; discrete (or unknown) GPUs keep ULTRA.
## Nothing else changes and no option is added; the player's saved choices always win.
## Test only: `--fr281-gpu=integrated|cpu|discrete` stands in for the adapter type (xvfb's llvmpipe reports none).
const PCS := preload("res://scripts/pc_settings.gd")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-firstrun281") and DisplayServer.get_name() != "headless"

static func defaults(s: Dictionary, cf: ConfigFile) -> void:
	if not on(): return
	var log_on := OS.get_cmdline_user_args().has("--firstrun281-probe")
	if not cf.has_section_key("settings", "window_mode") and not cf.has_section_key("settings", "window_size"):
		var ur := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var pick := ""
		for v in PCS.SIZES:
			if v.x <= ur.size.x * 0.85 and v.y <= ur.size.y * 0.85: pick = "%dx%d" % [v.x, v.y]
		if pick == "":
			s.window_mode = 1
			# and should they switch to WINDOWED later, a size that fits (the menu lists only those)
			var fit := "%dx%d" % [PCS.SIZES[0].x, PCS.SIZES[0].y]
			for v in PCS.SIZES: if v.x <= ur.size.x * 0.95 and v.y <= ur.size.y * 0.95: fit = "%dx%d" % [v.x, v.y]
			s.window_size = fit
		else: s.window_mode = 0; s.window_size = pick
		if log_on: print("[firstrun281] screen usable %s -> %s %s" % [ur.size, PCS.CHOICES.window_mode[int(s.window_mode)], s.window_size])
	if not cf.has_section_key("settings", "gfx_preset"):
		var t := RenderingServer.get_video_adapter_type()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--fr281-gpu="):
				t = {"integrated": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "cpu": RenderingDevice.DEVICE_TYPE_CPU, "discrete": RenderingDevice.DEVICE_TYPE_DISCRETE_GPU}.get(a.substr(12), t)
		var preset := 1 if t == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else (0 if t == RenderingDevice.DEVICE_TYPE_CPU else -1)
		if preset >= 0: PCS.set_preset(s, preset); s.gfx_preset = preset
		if log_on: print("[firstrun281] adapter type %d -> %s" % [t, PCS.CHOICES.gfx_preset[int(s.gfx_preset)]])
