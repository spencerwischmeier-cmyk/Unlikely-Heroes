extends RefCounted
## react496 hooks (see react496.gd). Kept apart so the kit and the weapon code load nothing else.
const WANT := ["pipe_", "pipeh_", "ventbox", "ventframe", "ventslat", "shut", "shutslat", "bin_lid", "gauge_rim", "gauge_needle", "sp_wheel"]
static var OFF: bool = OS.get_cmdline_user_args().has("--no-react496")
static var rec := {}          # key + place -> [key, batch key, transform]; a reload writes the same entries again
static var inst = null

## env361_kit's batch: a piece was added. Only the ones that can answer are kept
static func note(key: String, gk: String, xf: Transform3D) -> void:
	if OFF: return
	var k := key
	if key.begins_with("pipe"):
		if key.begins_with("pipe_cap"): return
		k = "pipeh_" if key.begins_with("pipeh_") else "pipe_"
	elif not WANT.has(key): return
	rec[k + str(xf.origin.snapped(Vector3.ONE * 0.001))] = [k, gk, xf]

## weapon_feel.impact(): a shot hit the world here
static func shot_at(pos: Vector3, n: Vector3) -> void:
	if inst != null and is_instance_valid(inst): inst.shot(pos, n)
