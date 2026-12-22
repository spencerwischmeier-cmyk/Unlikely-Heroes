extends RefCounted
## crowd498: what the crowd costs when nobody can see it. Off screen means MARGIN m or more outside the camera's view, so a
## person's own shadow (about 3 m long under the level's sun) and the next frames of a turning camera are covered too.
##   CLIPS   people off screen move their bones every 4th frame, with the time saved up (on screen: as before)
##   POSE    the head turns, leans and breathing of life107 rest while they are off screen
##   WRITES  a person whose place and heading did not change is not written again (each write walks through all their nodes)
## Where people go, what they do and how fast is untouched. `--no-crowd498`.
static var ON := not OS.get_cmdline_user_args().has("--no-crowd498")
const MARGIN := 4.0
const EVERY := 4

static var _frame := -1
static var _cam := false
static var _apex := Vector3.ZERO      # the view as a cone round its corners, its tip pulled back so its side is MARGIN m further out
static var _fwd := Vector3.FORWARD
static var _cos := 0.0

static func off(pos: Vector3) -> bool:
	if Engine.get_process_frames() != _frame: _look()
	if not _cam: return false
	var v := pos - _apex
	return v.dot(_fwd) < v.length() * _cos

static func _look() -> void:
	_frame = Engine.get_process_frames()
	var tr := Engine.get_main_loop() as SceneTree
	var cam := tr.root.get_camera_3d() if tr != null and ON else null
	_cam = cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	if not _cam: return
	var sz := tr.root.get_visible_rect().size
	var asp := maxf(sz.x / maxf(sz.y, 1.0), 1.0)      # a tall window: as if it were square
	var th := tan(deg_to_rad(cam.fov) * 0.5) * (1.0 if cam.keep_aspect == Camera3D.KEEP_HEIGHT or sz.x < sz.y else 1.0 / asp)
	var half := atan(th * sqrt(1.0 + asp * asp))
	_cos = cos(half)
	_fwd = -cam.global_basis.z.normalized()
	_apex = cam.global_position - _fwd * ((MARGIN + 0.9) / sin(half)) - Vector3(0, 0.9, 0)

## the same place and heading as the node already has (floats as the node keeps them)
static func same(n: Node3D, pos: Vector3, yaw: float) -> bool:
	return ON and n.position == pos and n.rotation.y == Vector3(0, yaw, 0).y
