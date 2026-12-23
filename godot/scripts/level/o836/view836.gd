extends RefCounted
## o836: what the camera can see this frame, the shadows it can see among it, and the counters of `--o836-check`.
const SLACK := 0.21        # sin 12 degrees: TURN, and 5 more for the tick in which the view turns
const LOW := -8.0          # the lowest ground a shadow is followed to

# ------------------------------------------------------------------ the picture
static var _frame := -1
static var _cam := false
static var _eye := Vector3.ZERO
static var _fwd := Vector3.FORWARD
static var _c := 1.0
static var _s := 0.0
static var _sun := Vector3.ZERO     # the way the sunlight goes, ZERO while there is no sun shadow
static var _sun_far := 0.0

static func look() -> void:
	_frame = Engine.get_process_frames()
	var tr := Engine.get_main_loop() as SceneTree
	var cam := tr.root.get_camera_3d() if tr != null else null
	_cam = cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	if not _cam: return
	var sz := tr.root.get_visible_rect().size
	var asp := maxf(sz.x / maxf(sz.y, 1.0), 1.0)
	var th := tan(deg_to_rad(cam.fov) * 0.5) * (1.0 if cam.keep_aspect == Camera3D.KEEP_HEIGHT or sz.x < sz.y else 1.0 / asp)
	var half := atan(th * sqrt(1.0 + asp * asp))
	_c = cos(half); _s = sin(half)
	var xf := cam.get_camera_transform()
	_eye = xf.origin
	_fwd = -xf.basis.z.normalized()
	var sun: DirectionalLight3D = Game.main.get("sun") if Game.main else null
	_sun = Vector3.ZERO
	if sun != null and sun.shadow_enabled and sun.visible:
		_sun = -sun.global_basis.z.normalized()
		_sun_far = sun.directional_shadow_max_distance
		if _sun.y > -0.05: _sun = Vector3.ZERO

## can a ball of radius r round p be in the picture (or be there a tick from now)?
static func seen(p: Vector3, r: float) -> bool:
	if Engine.get_process_frames() != _frame: look()
	if not _cam: return true
	var v := p - _eye
	var l2 := v.length_squared()
	if l2 <= r * r: return true
	var ax := v.dot(_fwd)
	return sqrt(maxf(l2 - ax * ax, 0.0)) * _c - ax * _s < r + SLACK * sqrt(l2)

## ... or the shadow it throws
static func shows(p: Vector3, r: float) -> bool:
	if seen(p, r): return true
	if not _cam: return true
	if _sun == Vector3.ZERO: return false
	var fall := maxf(p.y + r - LOW, 0.0) / -_sun.y * 0.5
	var mid := p + _sun * fall
	if (mid - _eye).length() - r - fall > _sun_far: return false
	return seen(mid, r + fall)

# ------------------------------------------------------------------ --o836-check
static var _n := {}
static var _t := 0
static func in_picture(what: String, e) -> void:
	if not e.asleep: return
	var cam := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	count(what + " asleep in the picture", cam == null or not cam.is_position_in_frustum(e.at))

static func count(what: String, same: bool, by := 0.0) -> void:
	var c: Array = _n.get_or_add(what, [0, 0, 0.0])
	c[0] += 1
	if not same: c[1] += 1
	c[2] = maxf(c[2], by)
	var now := Time.get_ticks_msec()
	if now - _t > 10000:
		_t = now
		print("[o836-check] ", ", ".join(_n.keys().map(func(k): return "%s %d of %d differ (most %.5f)" % [k, _n[k][1], _n[k][0], _n[k][2]])))
