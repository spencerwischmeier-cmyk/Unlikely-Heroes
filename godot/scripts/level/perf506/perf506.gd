extends RefCounted
## perf506 (2026-12-22): the sky's reflection map is drawn again only when something in it changed (PC, Forward+).
## The engine (4.7, servers/rendering/renderer_rd/environment/sky.cpp) draws the sky into its 256 px radiance map again,
## and filters one more roughness level of it, after ANY set_shader_parameter on the sky's material, also with the value
## it already has. light75 set the two horizon colours every frame, so on PC that went on all the time. Now a colour is
## set only when it differs from the last one set, and the sun's strength is left alone while its multiplier stays the
## same (the sky reads the sun; dividing and multiplying again could change its last bit).
## The picture is the same: the map drawn from the same inputs is the same map.
## `--no-perf506` = as before. `--perf506-log` prints how many frames of the last 5 s would have redrawn the map.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-perf506")
static var LOG: bool = OS.get_cmdline_user_args().has("--perf506-log")

static var _sets := 0          # frames with a colour set
static var _suns := 0          # frames in which a directional light the sky reads changed
static var _frames := 0
static var _was := []
static var _t := 0

## light75, once a frame after its writes (only with --perf506-log)
static func log_frame(set_now: bool, lights: Array) -> void:
	_frames += 1
	if set_now: _sets += 1
	var now := []
	for l in lights:
		if l == null: continue
		var d := l as DirectionalLight3D
		now.append(d.visible); now.append(d.light_energy); now.append(d.light_color); now.append(d.global_basis.z); now.append(d.sky_mode)
	if not _was.is_empty() and now != _was: _suns += 1
	_was = now
	if Time.get_ticks_msec() - _t < 5000: return
	_t = Time.get_ticks_msec()
	print("[perf506] %d frames: sky colours set in %d, sun or fill changed in %d" % [_frames, _sets, _suns])
	_frames = 0; _sets = 0; _suns = 0
