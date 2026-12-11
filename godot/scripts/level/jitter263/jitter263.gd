extends RefCounted
## jitter263: smooth motion on high refresh-rate PC screens (physics runs at 120 Hz with the engine's physics
## interpolation). `--no-jitter263` turns it off. PC tier only. Measured with jitter263_probe.gd (`--jitter263-probe`
## under `--fixed-fps 60/144/165/240`):
##  - Camera. pc127 takes the rig out of interpolation and poses it every drawn frame (mouse turns show at once). The
##    SpringArm and Camera3D under it stayed engine-interpolated, and the engine interpolates them from their poses at
##    the ticks, so the picture still followed the 120 Hz ticks and not pc127's per-frame pose: at 144 Hz it moved
##    on 5 frames of 6 and stepped back on the 6th; uneven 0.32 at 144, 0.47 at 165, 0.67 at 240 (0.05 at 60). The
##    arm and the camera now follow the rig's drawn pose (interpolation off for them). What the ticks still set on
##    them (boom length from the SpringArm, zoom, shake, recoil kick, fov) is blended between the last two ticks
##    here every drawn frame (Smooth), on top of the per-frame rig, so a fight zoom or shake doesn't step at 120 Hz.
##  - Dodger. He is moved every drawn frame (dodger_life.follow from _process) but was left interpolated, so the engine
##    drew him at his tick-time pose: at 240 Hz he moved every other frame (uneven 1.0). He now draws where he is put,
##    and he follows Vesk's drawn position (not the tick one), so his spring doesn't chase a 120 Hz staircase.
## Input timing (jump buffer, coyote time, dash buffer) already counts physics ticks, not drawn frames: unchanged.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jitter263") and Device.tier() == "pc"

## pc127 hook: the rig is posed per frame, so its arm and lens are too
static func cam_nodes(cam) -> void:
	if not ON or cam == null: return
	cam.arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sm := Smooth.new(); sm.name = "Jitter263Smooth"; sm.cam = cam
	cam.add_child.call_deferred(sm)

## Blends the arm's and the lens's tick-set local poses (and fov) between the last two ticks each drawn frame, and puts
## the tick values back before the next tick so game code only ever sees and sets the real ones.
class Smooth extends Node:
	var cam
	var pa := Transform3D(); var ca := Transform3D()    # arm local: previous / current tick
	var pc := Transform3D(); var cc := Transform3D()    # lens local
	var pf := 0.0; var cf := 0.0                        # fov
	var have := false
	var drawn := false
	class Pre extends Node:
		var o
		func _physics_process(_dt: float) -> void: o.restore()
	func _ready() -> void:
		process_priority = 1500                 # after pc127 poses the rig (1000)
		process_physics_priority = 100000       # after the rig update and the SpringArm have set this tick's pose
		var pre := Pre.new(); pre.o = self; pre.process_physics_priority = -100000; add_child(pre)
	func restore() -> void:
		if not drawn: return
		drawn = false
		cam.arm.transform = ca; cam.camera.transform = cc; cam.camera.fov = cf
	func _physics_process(_dt: float) -> void:
		var a: Transform3D = cam.arm.transform; var c: Transform3D = cam.camera.transform; var f: float = cam.camera.fov
		if not have or c.origin.distance_to(cc.origin) > 3.0 or a.origin.distance_to(ca.origin) > 3.0:
			pa = a; pc = c; pf = f; have = true     # first tick or a cut: no blend from far away
		else:
			pa = ca; pc = cc; pf = cf
		ca = a; cc = c; cf = f
	func _process(_dt: float) -> void:
		if not have or not cam.camera.current: return
		var t := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		cam.arm.transform = pa.interpolate_with(ca, t)
		cam.camera.transform = pc.interpolate_with(cc, t)
		cam.camera.fov = lerpf(pf, cf, t)
		drawn = true

## a node moved every drawn frame (Dodger's drone)
static func per_frame(n: Node) -> void:
	if ON and n: n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## where Vesk is drawn this frame (his tick position when off)
static func drawn(pl: Node3D) -> Vector3:
	return pl.get_global_transform_interpolated().origin if ON else pl.global_position
