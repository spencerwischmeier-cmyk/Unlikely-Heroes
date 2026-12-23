extends RefCounted
## set260: PC settings changed mid-game. `--no-set260` turns the fixes off.
##  - Display rows: the settings dict stores vsync / fps_cap as the menu shows them (menus.CHOICES = pc127's lists:
##    SMOOTH, ON, ADAPTIVE, OFF / NONE, 60, 120, 144, 165, 240), but pc_settings.apply_display read the same index
##    through its own older lists (OFF, ON, ADAPTIVE, SMOOTH / NONE, 30, 60, 90, 120...). At launch apply_display runs
##    last, so SMOOTH started with vsync OFF and a 60 cap started at 30 until any setting was touched (then pc127's
##    apply put it right). display() applies them through pc127's lists, once.
##  - pc126 (PC, Forward+) lifts the tuned look after the settings first apply: 2x MSAA next to TAA, mipmap bias
##    -0.5 with TAA, meshes keep detailed LODs (threshold 0.5), 8192 positional shadow atlas. Every later settings
##    apply (any row, even a volume slider) put the plain values back (MSAA off, LOD 1.0, atlas 4096). lifts() puts
##    pc126's on top again after each apply, scaled to the rows chosen.
const Pc127 := preload("res://scripts/systems/pc127.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-set260")

## pc126's render lifts are live (same test as pc126 itself)
static func pc126_on(part := "") -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-pc126") or (part != "" and a.has("--no-pc126-" + part)): return false
	return RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--set260-force-pc")

static func display(s: Dictionary) -> void:
	var args := OS.get_cmdline_user_args()
	var has_v := false; var has_f := false
	for a in args:
		if a.begins_with("--vsync="): has_v = true
		elif a.begins_with("--max-fps="): has_f = true
	if not has_v and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(Pc127.VSYNC_MODES[clampi(int(s.vsync), 0, Pc127.VSYNC_MODES.size() - 1)])
	if not has_f: Engine.max_fps = Pc127.FPS_CAPS[clampi(int(s.fps_cap), 0, Pc127.FPS_CAPS.size() - 1)]; preload("res://scripts/level/o729/o729.gd").player(Engine.max_fps)   # o729: the cap to go back to when the menu closes

static func lifts(s: Dictionary, vp: Viewport) -> void:
	if not ON: return
	if pc126_on("render"):
		if int(s.shadows) >= 2: vp.positional_shadow_atlas_size = 8192
		vp.mesh_lod_threshold = vp.mesh_lod_threshold * 0.5
	if pc126_on("aa"):
		var taa := vp.use_taa
		if taa: vp.msaa_3d = Viewport.MSAA_2X
		vp.texture_mipmap_bias = -0.5 if taa else 0.0

## A cutscene's rehearsal (cutscenes.gd preroll, behind the loading screen) mutes SFX / World / Voice / Amb and unmutes
## them when it is done. A settings apply meanwhile (any row: it sets every bus's mute from its slider) unmuted SFX and
## Voice, so the rest of the rehearsal's sounds played out loud. Keep them muted while it rehearses.
static func hold_mutes(cutscenes: Node) -> void:
	if not ON or cutscenes == null or not bool(cutscenes.get("rehearsing")): return
	for b in ["SFX", "World", "Voice", "Amb"]:
		var bi := AudioServer.get_bus_index(b)
		if bi >= 0: AudioServer.set_bus_mute(bi, true)
