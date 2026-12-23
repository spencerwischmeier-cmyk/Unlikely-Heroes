extends RefCounted
## o775 (2026-12-23, PC): the next idle scripts after o736. `--no-o775` = as before.
##   vis268          a ship is measured against the islands again only once it has flown far enough for the answer to change
##   cam293          only the hint signs near the lens are asked whether their board is hidden
##   lights226       steady lamps and windows ease on every third frame, a third of them at a time
##   level_skyharbor bounce pads at rest and swing hooks far from the lens stand still
##   mast_fx         sprockets, windsocks and screen bars less often from afar, a third of the beacons a frame, gulls not behind the lens
##   gizmart_actor, docks_look: rest out of the picture (o736's Rest736)
## `--o775-check` asks the old question beside the new one and counts any answer that differs.
const Device := preload("res://scripts/device.gd")
const O696 := preload("res://scripts/level/o696/o696.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o775") and not Device.phone()
static var CHECK: bool = OS.get_cmdline_user_args().has("--o775-check")
static var _asked := {}          # what -> [times asked, times wrong]
static var _behind := []         # [place, radius] called hidden this frame

## a flock of `r` metres round p, 80 m or more behind the lens: well outside the picture, a quick turn included
static func behind(p: Vector3, r: float) -> bool:
	var b := O696.hidden(p) and p.distance_squared_to(O696._at) > 6400.0
	if b and CHECK: _behind.append([p, r])
	return b

## metres from the lens
static func far(p: Vector3) -> float:
	var cam := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	return cam.global_position.distance_to(p) if cam else 0.0

## late736 calls this once the camera has its place for the frame
static func look(cam: Camera3D) -> void:
	if cam:
		for e in _behind: note("behind the lens", cam.get_frustum().any(func(q: Plane): return q.distance_to(e[0]) > float(e[1])))
	_behind.clear()

static func note(what: String, right: bool) -> void:
	var a: Array = _asked.get_or_add(what, [0, 0])
	a[0] += 1
	if not right:
		a[1] += 1
		if a[1] <= 5: print("[o775-check] MISS ", what)
	if a[0] == 1 or a[0] % 20000 == 0: print("[o775-check] %s: asked %d, wrong %d" % [what, a[0], a[1]])
