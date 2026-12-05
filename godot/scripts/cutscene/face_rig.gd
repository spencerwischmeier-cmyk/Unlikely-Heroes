class_name FaceRig
extends Node
## Vesk's face (face43; `--no-face43` turns it off). Drives the bones art/meshy/build_vesk_face.py added under `head`:
## jaw, lip_up, lip_corner.L/R, brow.L/R, lid.L/R. Created by vesk_actor.gd; nothing else needs to touch it.
##   expression   "neutral" "grumpy" "deadpan" "annoyed" "surprised" "angry" "smug" "sad": biases brows, lids and mouth corners
##                (smooth); scenes just set `vesk.expression = "deadpan"`.
##   Lip sync     on Snd.line_started for `speaker` the line's Rhubarb cues (audio/voice/lipsync/<id>.json, made by art/lipsync.py)
##                are played on the jaw/lips with crossfades, scaled by the recorded loudness; stressed syllables lift the brows.
##                A line without data gets a loudness-free jaw flap so the mouth still moves.
##   Always on    blinks every 2-6 s (sometimes double), slow brow/lid drift.
## All offsets are in head-local metres (the mesh is ~1.6 m tall).

static var ENABLED := not OS.get_cmdline_user_args().has("--no-face43")
static var _cache := {}

# shape -> [jaw open (rad), corner spread (+ wide / - pucker, m), lip_up lift (m), corner lift (m)]
const SHAPES := {
	"A": [0.0, 0.0, 0.0, 0.0],        # M B P: lips pressed
	"B": [0.05, 0.007, 0.0, 0.0],    # K S T EE: teeth nearly together
	"C": [0.145, 0.002, 0.002, 0.0],  # EH AE
	"D": [0.23, 0.0, 0.004, 0.0],     # AA: wide open
	"E": [0.105, -0.009, 0.0, 0.0],   # AO ER: rounded
	"F": [0.055, -0.017, 0.003, 0.0], # UW OW W: pucker
	"G": [0.04, 0.002, 0.007, 0.0],   # F V: teeth on the lower lip
	"H": [0.10, 0.0, 0.002, 0.0],    # L
	"X": [0.0, 0.0, 0.0, 0.0],        # rest
}
# expression -> brow_y, brow_roll (+ = inner ends up), lid_y (neg = lowered), corner lift, jaw slack, lip_up (snarl), brow_in (x, + = inward)
const EXPR := {
	"neutral":   [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	"grumpy":    [-0.007, -0.10, -0.004, -0.006, 0.0, 0.0, 0.004],
	"deadpan":   [0.001, 0.0, -0.009, -0.002, 0.0, 0.0, 0.0],
	"annoyed":   [-0.004, -0.06, -0.006, -0.005, 0.0, 0.002, 0.002],
	"surprised": [0.016, 0.06, 0.007, 0.0, 0.06, 0.0, 0.0],
	"angry":     [-0.012, -0.20, -0.005, -0.008, 0.02, 0.006, 0.007],
	"smug":      [0.003, 0.04, -0.004, 0.007, 0.0, 0.0, 0.0],
	"sad":       [0.002, 0.18, -0.005, -0.008, 0.0, 0.0, 0.0],
}
const BLINK_Y := -0.022
const BLINK_Z := 0.004

var expression := "neutral"
var speaker := "vesk"
var sk: Skeleton3D
var bone := {}               # name -> index
var rest := {}               # name -> rest origin
var line_id := ""
var line: Dictionary = {}
var line_t := -1.0           # seconds into the line, < 0 when not speaking
var _cue_i := 0
var _stress_i := 0
var _t := 0.0
var _next_blink := 2.0
var _blink_t := 9.0
var _blink_dbl := false
var _sm := {"jaw": 0.0, "wide": 0.0, "lipup": 0.0, "clift": 0.0, "brow": 0.0, "roll": 0.0, "lid": 0.0, "snarl": 0.0, "bin": 0.0, "slack": 0.0, "stress": 0.0}
var _loud := 0.0
var _seed := randf() * 100.0

func setup(skel: Skeleton3D) -> bool:
	sk = skel
	for n in ["jaw", "lip_up", "lip_corner.L", "lip_corner.R", "brow.L", "brow.R", "lid.L", "lid.R"]:
		var i := sk.find_bone(n)
		if i < 0: return false
		bone[n] = i; rest[n] = sk.get_bone_rest(i).origin
	Snd.line_started.connect(_on_line)
	_next_blink = randf_range(1.0, 3.0)
	return true

static func load_line(id: String) -> Dictionary:
	if _cache.has(id): return _cache[id]
	var p := "res://audio/voice/lipsync/%s.json" % id
	var d := {}
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary: d = j
	_cache[id] = d
	return d

func _on_line(id: String, sp: String, _text: String) -> void:
	if sp != speaker:
		line_t = -1.0
		return
	line_id = id; line = load_line(id); line_t = 0.0; _cue_i = 0; _stress_i = 0

func speaking() -> bool:
	return line_t >= 0.0

func update(dt: float) -> void:
	if sk == null: return
	_t += dt
	var tgt_jaw := 0.0; var tgt_wide := 0.0; var tgt_lip := 0.0; var tgt_cl := 0.0
	var stress_kick := 0.0
	if line_t >= 0.0:
		line_t += dt
		var dur: float = float(line.get("duration", 3.0))
		if line_t > dur + 0.15 or (Snd.voice_player != null and not Snd.voice_player.playing and line_t > 0.3):
			line_t = -1.0
		elif line.has("cues"):
			var lt := line_t + 0.045                       # the mouth leads the sound a touch
			var cues: Array = line["cues"]
			while _cue_i < cues.size() - 1 and float(cues[_cue_i][1]) <= lt: _cue_i += 1
			var s: Array = SHAPES.get(str(cues[_cue_i][2]), SHAPES["X"])
			# loudness at this moment (0..1), smoothed
			var env: Array = line.get("env", [])
			var fps: float = float(line.get("env_fps", 50))
			var ei := int(lt * fps)
			var e := float(env[clampi(ei, 0, env.size() - 1)]) / 100.0 if env.size() > 0 else 0.8
			_loud = lerpf(_loud, e, 1.0 - exp(-dt * 25.0))
			var amp := 0.45 + 0.75 * _loud
			tgt_jaw = s[0] * amp; tgt_wide = s[1]; tgt_lip = s[2]; tgt_cl = s[3]
			var st: Array = line.get("stress", [])
			while _stress_i < st.size() and float(st[_stress_i]) <= line_t:
				stress_kick = 1.0; _stress_i += 1
		else:
			var f := 0.5 + 0.5 * sin(_t * 13.0 + sin(_t * 5.0) * 2.0)
			tgt_jaw = 0.02 + 0.11 * f * (0.6 + 0.4 * sin(_t * 3.1)); tgt_wide = 0.004 * sin(_t * 7.0)
	else:
		_loud = lerpf(_loud, 0.0, 1.0 - exp(-dt * 10.0))
	var ex: Array = EXPR.get(expression, EXPR["neutral"])
	var kj := 1.0 - exp(-dt * (30.0 if line_t >= 0.0 else 14.0))   # fast but never a pop
	var ke := 1.0 - exp(-dt * 7.0)
	_sm["jaw"] = lerpf(_sm["jaw"], tgt_jaw, kj)
	_sm["wide"] = lerpf(_sm["wide"], tgt_wide, kj)
	_sm["lipup"] = lerpf(_sm["lipup"], tgt_lip, kj)
	_sm["clift"] = lerpf(_sm["clift"], tgt_cl + ex[3], ke)
	_sm["brow"] = lerpf(_sm["brow"], ex[0], ke)
	_sm["roll"] = lerpf(_sm["roll"], ex[1], ke)
	_sm["lid"] = lerpf(_sm["lid"], ex[2], ke)
	_sm["slack"] = lerpf(_sm["slack"], ex[4], ke)
	_sm["snarl"] = lerpf(_sm["snarl"], ex[5], ke)
	_sm["bin"] = lerpf(_sm["bin"], ex[6], ke)
	_sm["stress"] = maxf(_sm["stress"] * exp(-dt * 5.0), stress_kick)
	# blinks
	_next_blink -= dt
	if _next_blink <= 0.0 and _blink_t > 0.5:
		_blink_t = 0.0
		_blink_dbl = randf() < 0.15
		_next_blink = randf_range(2.0, 6.0)
	var blink := 0.0
	if _blink_t < 0.4:
		_blink_t += dt
		var u := _blink_t
		blink = clampf(u / 0.06, 0.0, 1.0) if u < 0.1 else clampf(1.0 - (u - 0.1) / 0.14, 0.0, 1.0)
		if _blink_t >= 0.4 and _blink_dbl: _blink_dbl = false; _blink_t = 0.0
	# slow drift so the face is never frozen
	var dr := sin(_t * 0.7 + _seed) * 0.0015 + sin(_t * 1.9 + _seed * 2.0) * 0.001
	var dl := sin(_t * 0.6 + _seed * 3.0) * 0.0015 + sin(_t * 2.3 + _seed) * 0.001
	var stress := float(_sm["stress"])
	var brow_l: float = _sm["brow"] + dl + stress * 0.010 + _loud * 0.002
	var brow_r: float = _sm["brow"] + dr + stress * 0.012 + _loud * 0.002
	var roll: float = _sm["roll"]
	var lid_base: float = _sm["lid"] + (stress * 0.003)
	var lid_y: float = lerpf(lid_base, BLINK_Y, blink)
	var lid_z := BLINK_Z * blink
	var bin: float = _sm["bin"]
	# jaw: rotation about the head's X axis; slack opens it a little for expressions like surprise
	var jaw_a: float = float(_sm["jaw"]) + float(_sm["slack"])
	sk.set_bone_pose_rotation(bone["jaw"], Quaternion(Vector3.RIGHT, jaw_a))
	var wide: float = _sm["wide"]; var cl: float = _sm["clift"]
	_pose("lip_corner.L", Vector3(wide, cl + absf(wide) * 0.0, -jaw_a * 0.02))
	_pose("lip_corner.R", Vector3(-wide, cl, -jaw_a * 0.02))
	_pose("lip_up", Vector3(0, float(_sm["lipup"]) + float(_sm["snarl"]) + jaw_a * 0.012, 0))
	_pose("brow.L", Vector3(-bin, brow_l, 0), -roll)
	_pose("brow.R", Vector3(bin, brow_r, 0), roll)
	_pose("lid.L", Vector3(0, lid_y, lid_z))
	_pose("lid.R", Vector3(0, lid_y, lid_z))

func _pose(n: String, off: Vector3, roll := 0.0) -> void:
	var i: int = bone[n]
	sk.set_bone_pose_position(i, rest[n] + off)
	if roll != 0.0 or n.begins_with("brow"): sk.set_bone_pose_rotation(i, Quaternion(Vector3.BACK, roll))
