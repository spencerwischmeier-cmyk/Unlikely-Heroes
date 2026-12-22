extends RefCounted
## mouse266: mouse aim and camera feel on PC. `--no-mouse266` turns it off. PC tier only.
## Measured with mouse266_probe.gd (`--mouse266-probe`, fixed mouse counts fed through Input.parse_input_event at
## `--fixed-fps 60/144/240`):
##  - Turn per count is the same at every frame rate (camera_rig adds `relative * mouse_sens` per event; no smoothing,
##    no acceleration), and the drawn view shows a mouse move on the frame it arrives (pc127 poses the rig per frame).
##  - The aim did not. Shots aim along cam.aim_dir() in player._combat, inside the physics tick and BEFORE that tick's
##    camera update, so the rig still held the previous tick's turn: every mouse move made since the last tick (at
##    144-240 Hz, the moves of the frames without a tick, plus this frame's) was missing from where the shot went.
##    Lead (`Aim`): at the start of each tick, before anything aims, the rig is turned on to the live yaw/pitch, so
##    the shot goes where the drawn crosshair points. Mouse only (pad look is applied inside the tick as before).
##  - Aim assist is pad-only (camera_rig checks player.using_pad), but using_pad only went false on a key or a mouse
##    click: after a pad session, mouse-only aiming still had the pad pull. A real mouse move now counts too.
##  - Turn per count depended on the window size: camera_rig turned by InputEventMouseMotion.relative, which Godot
##    scales by the canvas_items stretch (1600x900 base), so the same mouse turned 1/1.2 as far at 1080p, 1/1.6 at
##    1440p and 1/2.4 at 4K (and differently in a resized window). It now turns by screen_relative (raw counts), and
##    the default sensitivity is matched to a 1080p screen, so 1080p players feel no change.
## Sensitivity and invert come from one place (camera_rig.mouse_sens / invert_x / invert_y) and the aim is the
## camera's own forward, so they apply to both.
const Device := preload("res://scripts/device.gd")
static var _a := OS.get_cmdline_user_args()
static var ON: bool = not _a.has("--no-mouse266") and Device.tier() == "pc"
## the probe drives the camera with synthetic mouse counts; a headless window can't capture the mouse
static var FAKE_CAPTURE: bool = _a.has("--mouse266-probe")

## camera_rig: mouse look is live (captured mouse, or the probe)
static func captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or FAKE_CAPTURE

## the stretch scale a 1080p screen had (1600x900 base): screen counts x this = the old 1080p turn
const AT_1080P := 1600.0 / 1920.0

## camera_rig._unhandled_input: a mouse motion's relative in raw counts (matched to the old 1080p feel)
static func raw(e: InputEvent) -> InputEvent:
	if not ON or not (e is InputEventMouseMotion): return e
	var m := (e as InputEventMouseMotion).duplicate() as InputEventMouseMotion
	m.relative = m.screen_relative * AT_1080P
	return m

## player.gd: a real mouse move (not a 1-count wobble) means the player is on mouse, as a key or click does
static func mouse_moved(e: InputEvent) -> bool:
	return ON and e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 4.0

## Turns the rig on to the live yaw/pitch at the start of each physics tick (after pc127 puts the tick pose back),
## so whatever aims inside the tick sees the turn the drawn view already shows.
class Aim extends Node:
	var pitch_off := 0.0
	var have := false
	class Late extends Node:
		var o
		func _physics_process(_dt: float) -> void: o.after()
	func _ready() -> void:
		process_physics_priority = -900          # after pc127's restore (-1000), before the player (0)
		var l := Late.new(); l.o = self; l.process_physics_priority = 100000; add_child(l)
	## after the tick's camera update: what the rig's pitch holds on top of the player's pitch (tilt, kicks)
	func after() -> void:
		var cam = Game.cam
		if cam == null: return
		pitch_off = cam.pitch_node.rotation.x - clampf(cam.pitch, -0.7, 0.55)
		have = true
	func _physics_process(_dt: float) -> void:
		var cam = Game.cam
		var p = Game.player
		if not have or cam == null or p == null or preload("res://scripts/level/pad499/pad499.gd").aim(p) or not cam.camera.current: return
		var dy: float = angle_difference(cam.rotation.y, cam.yaw + PI + cam.extra_yaw)
		var dp: float = clampf(cam.pitch, -0.7, 0.55) + pitch_off - cam.pitch_node.rotation.x
		if absf(dy) > 1.0 or absf(dp) > 1.0: return      # something else posed the rig (cutscene, snap): leave it
		cam.rotation.y += dy
		cam.pitch_node.rotation.x += dp
