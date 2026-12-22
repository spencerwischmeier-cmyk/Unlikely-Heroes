extends RefCounted
## w652 / w653: what each pose is, for the pose layer (pose_mod.gd). Offsets are in arm lengths (see there).
## `t` is seconds into the pose; small movement keeps it from freezing.

const FAT := {goat = 0.0, bird = 0.0, frog = 0.22, mole = 0.28}
const DOWN := Vector3(0.6, -1.0, -0.15)

static func apply(m, pose: String, t: float, at := Vector3.INF) -> void:
	m.arms = [{}, {}]; m.look = Vector3.INF; m.look_w = 1.0; m.lean = 0.0; m.dip = 0.0
	match pose:
		"watch":            # the left wrist up in front, a look down at it, a little shake of the wrist
			var j := 0.03 * sin(t * 16.0) * smoothstep(0.9, 1.0, t) * (1.0 - smoothstep(1.3, 1.5, t))
			m.arms[1] = {ref = "sh", v = Vector3(-0.22, -0.2 + j, 0.62), pole = Vector3(1.0, -0.6, 0.0)}
			m.dip = 0.42; m.lean = 0.05
		"point":            # the right arm out at something up there, the face on it
			m.arms[0] = {ref = "aim", v = at + Vector3(0, sin(t * 2.4), 0) * 0.02 * 60.0, pole = DOWN}
			m.look = at; m.lean = -0.06
		"gaze":             # someone else pointed: where?
			m.look = at; m.lean = -0.05
		"shade":            # a hand over the eyes, looking the same way
			m.arms[0] = {ref = "head", v = Vector3(0.12, 0.3, 0.5), pole = Vector3(1.0, -0.4, 0.0)}
			m.look = at; m.lean = -0.04
		"brow":             # phew: the back of the hand across the forehead
			var s := smoothstep(0.5, 1.3, t)
			m.arms[0] = {ref = "head", v = Vector3(lerpf(-0.15, 0.3, s), 0.3, lerpf(0.52, 0.42, s)), pole = Vector3(1.0, -0.5, 0.1)}
			m.dip = 0.12; m.lean = 0.06
		"chest":            # a hand on the heart and a long breath out
			var o := smoothstep(0.6, 1.8, t)
			m.arms[0] = {ref = "chest", v = Vector3(-0.1, 0.02, 0.45), pole = DOWN}
			m.lean = lerpf(-0.1, 0.12, o); m.dip = lerpf(-0.15, 0.25, o)
		"up":               # both arms up, pumping
			var p := 0.07 * sin(t * 9.0)
			m.arms[0] = {ref = "sh", v = Vector3(0.35, 0.86 + p, 0.12), pole = Vector3(1.0, 0.0, 0.2)}
			m.arms[1] = {ref = "sh", v = Vector3(0.35, 0.86 - p, 0.12), pole = Vector3(1.0, 0.0, 0.2)}
			m.lean = -0.08; m.dip = -0.15
		"fist":             # one fist up
			m.arms[0] = {ref = "sh", v = Vector3(0.2, 0.75 + 0.12 * sin(t * 8.0), 0.3), pole = Vector3(1.0, -0.3, 0.2)}
			m.lean = -0.04
