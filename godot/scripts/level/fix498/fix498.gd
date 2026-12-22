extends RefCounted
## fix498 (`--no-fix498` = off): two finds from sweeping the 12-21 battery logs.
##  - sky208 lists the level's meshes by id and boxes them a slice a frame. A mesh taken out of the tree in between still counts as
##    "visible" with no parent, so reading its parent's name failed (sky208.gd:124); the list never moved past it, and the sky
##    traffic went without its detours for as long as that mesh lived. Pieces outside the tree are now passed over.
##  - The title camera is posed every drawn frame, but physics interpolation was left on for it ("Interpolated Camera3D triggered
##    from outside physics process"), so above the tick rate (120 a second) the title view moved in uneven steps. Off, like the cutscene and follow cameras.
##  - The set-piece beat camera is posed on physics ticks, so it keeps its interpolation, but a later beat's cut was blended with
##    where the camera stood at the end of the one before, for up to a tick. The cut now resets it.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix498")

## sky208: a listed piece that is no longer in the level
static func gone(n: Node) -> bool:
	return ON and not n.is_inside_tree()

## a camera posed in _process
static func drawn(cam: Camera3D) -> void:
	if ON: cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## a camera moved on physics ticks that has just been put somewhere else
static func cut(cam: Camera3D) -> void:
	if ON: cam.reset_physics_interpolation()
